// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Relay.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import MossNostrKit
import Combine
import Foundation

extension ExternalRelay: EventVerifying {

    /// Sends a request through the externally managed relay transport.
    public func send(request: RequestMsg) throws {
        if case .error = state {
            NostrLog.error("ExternalRelay is in error state.\(url.absoluteString)")
            throw RelayRequestError.notConnected
        }
        if state == .unavailable {
            NostrLog.error("ExternalRelay is in \(state) state.\(url.absoluteString)")
            throw RelayRequestError.notConnected
        }
        if !request.isPushIntoQueue && state != .connected {
            NostrLog.error("ExternalRelay is not connected, cannot send request.\(url.absoluteString)")
            throw RelayRequestError.notConnected
        }
        queue.async {
            self.requestCache.append(request)

            guard self.state == .connected else {
                NostrLog.error("ExternalRelay is not connected, cannot send request.\(self.url.absoluteString)")
                return
            }

            for req in self.requestCache {
                if ProcessInfo.processInfo.environment["ENABLE_RELAY_MESSAGE_LOG"] == "1" {
                    NostrLog.debug("ExternalRelay send \(self.url.absoluteString) transport req \(req.logSummary).")
                }
                self.transport.send(URLSessionWebSocketTask.Message.string(req.text))
            }
            self.requestCache.removeAll()
        }
    }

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

    public func closeSubscription(with subscriptionId: String) throws {
        guard let request = RelayRequest.close(subscriptionId: subscriptionId).encoded else {
            throw RelayRequestError.invalidRequest
        }
        try send(request: RequestMsg(text: request))
    }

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
