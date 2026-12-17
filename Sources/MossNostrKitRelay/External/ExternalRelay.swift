// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Relay.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import MossNostrKit
import Combine
import Foundation

public protocol ExternalRelayDelegate: AnyObject {
    func relayStateDidChange(_ relay: ExternalRelay, state: RelayState)
    func relay(_ relay: ExternalRelay, didReceive event: RelayEvent)
    func relay(_ relay: ExternalRelay, didSendEvent event: RelaySendEvent)
    func relay(_ relay: ExternalRelay, didEose event: RelayEoseEvent)
}

/// A Nostr relay facade backed by an externally managed WebSocket transport.
///
/// ``ExternalRelay`` handles Nostr protocol messages and request buffering without
/// opening, closing, or reconnecting the physical socket. Use it when multiple
/// protocol layers share one Gateway WebSocket connection.
public final class ExternalRelay: ObservableObject {
    /// Publishes the relay's current state.
    @Published public internal(set) var state: RelayState = .notConnected {
        didSet {
            if state != oldValue {
                delegate?.relayStateDidChange(self, state: state)
            }
        }
    }

    public let transport: any ExternalRelayTransport
    internal let identityURL: URL
    public var url: URL {
        transport.url
    }

    internal var requestCache: [RequestMsg] = []
    internal let queue = DispatchQueue(label: "com.nostr.externalrelay.queue", qos: .utility)

    /// Publishes all events received by the relay.
    public private(set) var events = PassthroughSubject<RelayEvent, Never>()

    /// Publishes all event delivery results received by the relay.
    public private(set) var sendEvents = PassthroughSubject<RelaySendEvent, Never>()

    public weak var delegate: ExternalRelayDelegate?

    private var transportStateSubscription: AnyCancellable?
    private var transportMessageSubscription: AnyCancellable?
    private var stateSubscription: AnyCancellable?

    deinit {
        NostrLog.info("ExternalRelay deinit: \(url)")
    }

    public init(transport: any ExternalRelayTransport) throws {
        _ = try URL.validateRelayURL(transport.url)

        self.transport = transport
        self.identityURL = transport.url

        bindTransportState()
        bindTransportMessages()
        observeState()
    }

    private func bindTransportState() {
        transportStateSubscription = transport.statePublisher
            .sink { [weak self] transportState in
                guard let self else { return }
                switch transportState {
                case .connected:
                    self.state = .connected
                    NostrLog.info("ExternalRelay connected: \(self.url)")
                case .notConnected:
                    self.state = .notConnected
                    NostrLog.info("ExternalRelay disconnected: \(self.url)")
                case .connecting:
                    self.state = .connecting
                case .error(let error):
                    self.state = .error(error)
                    NostrLog.error("ExternalRelay error: \(error), url: \(self.url)")
                case .unavailable:
                    self.state = .unavailable
                    NostrLog.error("ExternalRelay transport unavailable: \(self.url)")
                }
            }
    }

    private func bindTransportMessages() {
        transportMessageSubscription = transport.messagePublisher
            .sink { [weak self] message in
                guard let self else { return }
                self.receive(message)
                if ProcessInfo.processInfo.environment["ENABLE_RELAY_MESSAGE_LOG"] == "1" {
                    NostrLog.debug("ExternalRelay message: \(message.logSummary) from: \(self.url)")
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
                    NostrLog.error("ExternalRelay dropped event with invalid id or signature: \(event.id) from: \(url)")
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

        stateSubscription = $state.sink { [weak self] receiveValue in
            guard let self, receiveValue == .connected else {
                return
            }
            self.queue.async {
                for req in self.requestCache {
                    if ProcessInfo.processInfo.environment["ENABLE_RELAY_MESSAGE_LOG"] == "1" {
                        NostrLog.debug("ExternalRelay \(self.url.absoluteString) send transport req \(req.logSummary).")
                    }
                    self.transport.send(URLSessionWebSocketTask.Message.string(req.text))
                }
                self.requestCache.removeAll()
            }
        }
    }
}
