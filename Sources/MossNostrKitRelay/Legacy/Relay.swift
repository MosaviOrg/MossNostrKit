// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Relay.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import MossNostrKit
import Combine
import Foundation

/// An optional interface for receiving state updates and events
public protocol RelayDelegate: AnyObject {
    func relayStateDidChange(_ relay: Relay, state: Relay.State)
    func relay(_ relay: Relay, didReceive event: RelayEvent)
    func relay(_ relay: Relay, didSendEvent event: RelaySendEvent)
    func relay(_ relay: Relay, didEose event: RelayEoseEvent)
    func prepareRequest(url: URL) -> URLRequest?
}

// MARK: Relay Base
public class Relay: ObservableObject {
    public typealias State = RelayState

    /// A Publisher that publishes the relay's current state.
    @Published public internal(set) var state: State = .notConnected {
        didSet {
            if state != oldValue {
                delegate?.relayStateDidChange(self, state: state)
            }
        }
    }

    let socket: WebSocket
    private var socketSubscription: AnyCancellable?
    public var url: URL {
        socket.url
    }
    internal var stateSubscription: AnyCancellable?
    internal var requestCache: [RequestMsg] = []
    internal let queue: DispatchQueue = DispatchQueue(label: "com.relay.queue", qos: .utility)

    /// The number of consecutive WebSocket connection failures.
    internal var consecutiveFailures = 0
    /// The maximum number of consecutive connection failures.
    internal let MAX_CONSECUTIVE_FAILURES = 30
    internal let MAX_RECONNECT_INTERVAL: TimeInterval = 2  // Maximum reconnect interval: 2 seconds.
    internal let connectionLock = NSLock()
    /// A Publisher that publishes all events the relay receives.
    public private(set) var events = PassthroughSubject<RelayEvent, Never>()

    /// A Publisher that publishes all events the relay send result.
    public private(set) var sendEvents = PassthroughSubject<RelaySendEvent, Never>()

    /// An optional delegate interface for receiving state updates and events
    public weak var delegate: RelayDelegate?

    deinit {
        NostrLog.info("Relay deinit: \(url)")
    }

    /// Creates a new Relay with the provided URL.
    /// - Parameter url: The websocket URL of the relay
    ///
    /// > Important: The url must have a websocket scheme (e.g. "wss" or "ws").
    public init(url: URL) throws {

        _ = try URL.validateRelayURL(url)

        socket = WebSocket(url)
        socket.delegate = self
        socketSubscription = socket.subject
            .sink { [weak self] event in
                guard let self else { return }
                switch event {
                case .connected:
                    // Reset the retry counter after a successful connection.
                    self.consecutiveFailures = 0
                    self.state = .connected
                    NostrLog.info("Relay \(event.description): \(url)")
                case .message(let message):
                    self.receive(message)
                    if ProcessInfo.processInfo.environment["ENABLE_RELAY_MESSAGE_LOG"] == "1" {
                        NostrLog.debug("Relay received message: \(message.logSummary) from: \(url)")
                    }
                case .disconnected:
                    self.state = .notConnected
                    NostrLog.info("Relay \(event.description): \(url)")
                case .error(let error):
                    // Count the connection failure.
                    self.consecutiveFailures += 1
                    if self.consecutiveFailures >= self.MAX_CONSECUTIVE_FAILURES {
                        // Mark the relay unavailable after reaching the retry limit.
                        self.state = .unavailable
                        NostrLog.error("Relay unavailable: \(url)")
                    } else {
                        self.state = .error(error)
                        NostrLog.error("Relay \(event.description): \(url)")
                    }
                }
            }
    }

    private func receive(_ message: URLSessionWebSocketTask.Message) {
        func handle(messageData: Data) {
            let response = RelayResponse.decode(data: messageData)
            switch response {
            case .event(let subscriptionId, let event):
                // Drop events whose id or signature does not match; never pass forged events on.
                guard ReceivedEventVerifier.shared.isValid(event) else {
                    NostrLog.error("Relay dropped event with invalid id or signature: \(event.id) from: \(url)")
                    return
                }
                let resolvedEvent = event.convertToSubEvent()
                let relayEvent = RelayEvent(event: resolvedEvent, subscriptionId: subscriptionId)
                events.send(relayEvent)
                delegate?.relay(self, didReceive: relayEvent)
            case .ok(let eventId, let success, let okMsg):
                let relaySendEvent = RelaySendEvent(eventId: eventId, relayURL: self.url, success: success, message: okMsg.message)
                sendEvents.send(relaySendEvent)
                delegate?.relay(self, didSendEvent: relaySendEvent)
            case .eose(let subscriptionId):
                let event = RelayEoseEvent(subscriptionId: subscriptionId, relayURL: self.url)
                delegate?.relay(self, didEose: event)
            default:
                break
            }
        }

        switch message {
        case .data(let data):
            handle(messageData: data)
        case .string(let string):
            if let data = string.data(using: .utf8) {
                handle(messageData: data)
            }
        @unknown default:
            break
        }
    }

    internal func observeState() {
        guard stateSubscription == nil else {
            return
        }

        stateSubscription = $state.sink { receiveValue in
            guard receiveValue == .connected else {
                return
            }
            self.queue.async {
                for req in self.requestCache {
                    if ProcessInfo.processInfo.environment["ENABLE_RELAY_MESSAGE_LOG"] == "1" {
                        NostrLog.debug("observeState \(self.url.absoluteString) send socket req \(req.logSummary).")
                    }
                    self.socket.send(URLSessionWebSocketTask.Message.string(req.text))
                }
                self.requestCache.removeAll()
            }
        }
    }
}
