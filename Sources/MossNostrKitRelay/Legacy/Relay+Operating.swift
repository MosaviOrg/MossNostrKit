// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Relay.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import MossNostrKit
import Combine
import Foundation

extension Relay: RelayOperating, EventVerifying {

    /// Connects to the relay if it is not already in a connected or connecting state.
    public func connect() {
        connectionLock.lock()
        defer {
            connectionLock.unlock()
        }
        observeState()
        guard state != .connecting && state != .connected && state != .attemptReconnecting && state != .unavailable else {
            return
        }
        state = .connecting
        socket.connect()
    }

    /// Disconnects from the relay if it is in a connected or connecting state.
    public func disconnect() {
        // Cancel the state subscription to break the retention cycle.
        stateSubscription?.cancel()
        stateSubscription = nil
        let reason = WebSocketDisconnectReason.clientDisconnect
        socket.disconnect(reason: reason.rawValue.data(using: .utf8))
    }

    /// Reconnects the WebSocket immediately.
    public func reconnect() {
        connectionLock.lock()
        defer {
            connectionLock.unlock()
        }
        switch state {
        case .error(_), .notConnected:
            break
        default:
            return
        }

        self.state = .connecting
        self.socket.reconnect()
    }

    /// Schedules a WebSocket reconnection attempt.
    public func scheduleReconnect() {
        connectionLock.lock()
        defer {
            connectionLock.unlock()
        }
        // Only disconnected or errored relays may reconnect.
        switch state {
        case .error(_), .notConnected:
            break
        default:
            return
        }

        // Mark the relay as waiting to reconnect.
        state = .attemptReconnecting
        // The first failure reconnects immediately. The original exponential
        // backoff remains disabled and later retries use the maximum interval.
        // let interval = consecutiveFailures <= 1 ? 0 : min(pow(2.0, Double(consecutiveFailures)), MAX_RECONNECT_INTERVAL)
        let interval = consecutiveFailures <= 1 ? 0 : MAX_RECONNECT_INTERVAL
        DispatchQueue.global().asyncAfter(deadline: .now() + interval) { [weak self] in
            self?.state = .connecting
            self?.socket.reconnect()
        }
    }

    /// Sends a request to the relay.
    /// - Parameter request: The request to send
    public func send(request: RequestMsg) throws {
        if case .error = state {
            NostrLog.error("🔴🔴 Relay is in error state.\(url.absoluteString)")
            throw RelayRequestError.notConnected
        }
        if state == .unavailable {
            NostrLog.error("🔴🔴 Relay is in \(state) state.\(url.absoluteString)")
            throw RelayRequestError.notConnected
        }
        // Requests that cannot be queued fail immediately while disconnected.
        if !request.isPushIntoQueue && self.state != .connected {
            NostrLog.error("🟡🟡 Relay is not connected, cannot send request.\(self.url.absoluteString)")
            throw RelayRequestError.notConnected
        }
        queue.async {
            self.requestCache.append(request)

            guard self.state == .connected else {
                NostrLog.error("🟡🟡 Relay is not connected, cannot send request.\(self.url.absoluteString)")
                return
            }

            for req in self.requestCache {
                if ProcessInfo.processInfo.environment["ENABLE_RELAY_MESSAGE_LOG"] == "1" {
                    NostrLog.debug("send \(self.url.absoluteString) socket req \(req.logSummary).")
                }
                self.socket.send(URLSessionWebSocketTask.Message.string(req.text))
            }
            self.requestCache.removeAll()
        }
    }

    /// Sends a request to the relay with the provided filter.
    /// - Parameter filter: The filter to send to the relay
    /// - Parameter subscriptionId: The subscription id to use with this relay for this subscription.
    /// - Returns: The subscription id
    ///
    /// Call this function to begin a new subscription to the relay, which should
    /// respond with events that match the provided filter.
    @discardableResult
    public func subscribe(with filters: [Filter], subscriptionId: String = UUID().uuidString) throws -> String {
        if filters.isEmpty {
            throw RelayRequestError.emptyFilters
        }
        guard let request = RelayRequest.request(subscriptionId: subscriptionId, filters: filters).encoded else {
            throw RelayRequestError.invalidRequest
        }
        try send(request: RequestMsg(text: request))
        return subscriptionId
    }

    /// Sends a request to the relay to close the subscription with the provided id.
    /// - Parameter subscriptionId: The subscription id to close
    ///
    /// Call this function to cleanly close the subscription with the relay
    /// when the results of the subscription are no longer needed.
    public func closeSubscription(with subscriptionId: String) throws {
        guard let request = RelayRequest.close(subscriptionId: subscriptionId).encoded else {
            throw RelayRequestError.invalidRequest
        }
        try send(request: RequestMsg(text: request))
    }

    /// Publishes an event to the relay.
    /// - Parameter event: The ``NostrEvent`` to publish
    public func publishEvent(_ event: NostrEvent) throws {
        try verifyEvent(event)

        guard let request = RelayRequest.event(event).encoded else {
            throw RelayRequestError.invalidRequest
        }

        try send(request: RequestMsg(text: request, isPushIntoQueue: false))
    }
    public func publishEvents(_ events: [NostrEvent]) throws {
        for event in events {
            try verifyEvent(event)
        }
        guard let request = RelayRequest.events(events).encoded else {
            throw RelayRequestError.invalidRequest
        }
        try send(request: RequestMsg(text: request, isPushIntoQueue: false))
    }
}

// MARK: - RelayOperating
public protocol RelayOperating {
    func connect()
    func disconnect()
    func reconnect()
    func send(request: RequestMsg) throws
    func subscribe(with filters: [Filter], subscriptionId: String) throws -> String
    func closeSubscription(with subscriptionId: String) throws
    func publishEvent(_ event: NostrEvent) throws
    var events: PassthroughSubject<RelayEvent, Never> { get }
}
