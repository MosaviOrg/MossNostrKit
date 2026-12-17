// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/RelayPool.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import MossNostrKit
import Combine
import Foundation

/// A relay pool for externally managed WebSocket connections.
///
/// Unlike ``RelayPool``, this type does not connect, reconnect, or disconnect
/// relays. It binds delegates, merges Nostr events, and dispatches protocol
/// requests to the attached relays.
public final class ExternalRelayPool: Observable {

    public private(set) var relays = Set<ExternalRelay>()

    public var connectableRelayCount: Int {
        relays.filter { $0.state == .connected || $0.state == .connecting }.count
    }

    public var connectedRelayCount: Int {
        relays.filter { $0.state == .connected }.count
    }

    public var unavailableRelayCount: Int {
        relays.filter { $0.state == .unavailable }.count
    }

    @Published public private(set) var events = PassthroughSubject<RelayEvent, Never>()

    private var subListeners: [SubscriptionId: RelaySubOptions] = [:]

    public weak var delegate: RelayPoolDelegate?

    private var cancellable: AnyCancellable?

    private let queue = DispatchQueue(label: "com.nostr.externalrelaypool")

    public convenience init(transports: [any ExternalRelayTransport], delegate: RelayPoolDelegate? = nil) throws {
        let relays = try Set(transports.map { try ExternalRelay(transport: $0) })
        self.init(relays: relays, delegate: delegate)
    }

    public init(relays: Set<ExternalRelay> = [], delegate: RelayPoolDelegate? = nil) {
        self.relays = relays
        self.delegate = delegate
        setUpRelays()
    }

    private func setUpRelays() {
        relays.forEach { setUpRelay($0) }
        updateEventsPublisher()
    }

    private func setUpRelay(_ relay: ExternalRelay) {
        relay.delegate = self
    }

    private func updateEventsPublisher() {
        let mergedEvents = Publishers.MergeMany(relays.map { $0.events })
        cancellable =
            mergedEvents
            .sink { [weak self] event in
                self?.events.send(event)
            }
    }

    public func add(transport: any ExternalRelayTransport) throws {
        let relay = try ExternalRelay(transport: transport)
        add(relay: relay)
    }

    public func add(relay: ExternalRelay) {
        guard !relays.contains(relay) else {
            NostrLog.info("Could not add external relay because it was already in the pool: \(relay.url)")
            return
        }

        NostrLog.info("ExternalRelayPool add relay: \(relay.url)")
        relays.insert(relay)
        setUpRelay(relay)
        updateEventsPublisher()
    }

    public func remove(relay: ExternalRelay) {
        removeRelay(withURL: relay.identityURL)
        updateEventsPublisher()
    }

    public func removeRelay(withURL relayURL: URL) {
        let matches = relays.filter { $0.identityURL == relayURL }
        matches.forEach {
            NostrLog.info("ExternalRelayPool remove relay: \($0.url)")
            relays.remove($0)
        }
    }
}

extension ExternalRelayPool: RelayPoolProtocol {
    public var relayCount: Int {
        relays.count
    }

    public var isEmpty: Bool {
        relays.isEmpty
    }

    public func forEachRelay(_ body: (any RelayProtocol) -> Void) {
        relays.forEach { body($0) }
    }
}

extension ExternalRelayPool {
    public func send(request: RequestMsg) {
        relays.forEach { try? $0.send(request: request) }
    }

    @discardableResult
    public func subscribe(with filters: [Filter], subscriptionId: String = UUID().uuidString) -> String {
        setSubListeners(subscriptionId: subscriptionId, relaySubOptions: RelaySubOptions())

        relays.forEach {
            do {
                try $0.subscribe(with: filters, subscriptionId: subscriptionId)
            } catch RelayRequestError.emptyFilters, RelayRequestError.notConnected {
                let event = RelayEoseEvent(subscriptionId: subscriptionId, relayURL: $0.url, error: RelayRequestError.notConnected)
                $0.delegate?.relay($0, didEose: event)
            } catch {
                NostrLog.error("An error occurred while subscribing to an external relay (\($0.url)) with a filter: \(error)")
                let event = RelayEoseEvent(subscriptionId: subscriptionId, relayURL: $0.url, error: error)
                $0.delegate?.relay($0, didEose: event)
            }
        }
        return subscriptionId
    }

    public func closeSubscription(with subscriptionId: String) {
        removeSubListeners(subscriptionId: subscriptionId)
        relays.forEach {
            do {
                try $0.closeSubscription(with: subscriptionId)
            } catch {
                NostrLog.error("An error occurred while closing a subscription with an external relay (\($0.url)) with subscription id: \(subscriptionId): \(error)")
            }
        }
    }

    public func publishEvent(_ event: NostrEvent) {
        relays.forEach {
            do {
                try $0.publishEvent(event)
            } catch RelayRequestError.notConnected {
                let relaySendEvent = RelaySendEvent(eventId: event.id, relayURL: $0.url, success: false, message: "notConnected")
                $0.delegate?.relay($0, didSendEvent: relaySendEvent)
            } catch {
                NostrLog.error("An error occurred while publishing an event to an external relay (\($0.url)): \(error)")
                let relaySendEvent = RelaySendEvent(eventId: event.id, relayURL: $0.url, success: false, message: error.localizedDescription)
                $0.delegate?.relay($0, didSendEvent: relaySendEvent)
            }
        }
    }

    public func publishEvents(_ events: [NostrEvent]) {
        guard let firstEvent = events.first else { return }

        relays.forEach {
            do {
                try $0.publishEvents(events)
            } catch RelayRequestError.notConnected {
                let relaySendEvent = RelaySendEvent(eventId: firstEvent.id, relayURL: $0.url, success: false, message: "notConnected")
                $0.delegate?.relay($0, didSendEvent: relaySendEvent)
            } catch {
                NostrLog.error("An error occurred while publishing events to an external relay (\($0.url)): \(error)")
                let relaySendEvent = RelaySendEvent(eventId: firstEvent.id, relayURL: $0.url, success: false, message: error.localizedDescription)
                $0.delegate?.relay($0, didSendEvent: relaySendEvent)
            }
        }
    }

    public func recordPublishedEvent(subscriptionId: String, eventId: String) {
        queue.sync {
            guard let subOptions = subListeners[subscriptionId] else {
                return
            }
            subOptions.checkAndAddEvent(with: eventId)
        }
    }

    private func setSubListeners(subscriptionId: String, relaySubOptions: RelaySubOptions) {
        queue.sync {
            if subListeners[subscriptionId] == nil {
                subListeners[subscriptionId] = relaySubOptions
            }
        }
    }

    private func removeSubListeners(subscriptionId: String) {
        _ = queue.sync {
            subListeners.removeValue(forKey: subscriptionId)
        }
    }

    private func hasSameEvent(subscriptionId: String, eventId: String) -> Bool {
        queue.sync {
            guard let subOptions = subListeners[subscriptionId] else {
                return false
            }
            return subOptions.checkAndAddEvent(with: eventId)
        }
    }
}

extension ExternalRelayPool: ExternalRelayDelegate {
    public func relayStateDidChange(_ relay: ExternalRelay, state: RelayState) {
        delegate?.relayStateDidChange(relay, state: state)
    }

    public func relay(_ relay: ExternalRelay, didReceive event: RelayEvent) {
        if hasSameEvent(subscriptionId: event.subscriptionId, eventId: event.event.id) {
            return
        }
        delegate?.relayPool(self, didReceive: event)
    }

    public func relay(_ relay: ExternalRelay, didSendEvent event: RelaySendEvent) {
        delegate?.relayPool(self, didSendEvent: event)
    }

    public func relay(_ relay: ExternalRelay, didEose event: RelayEoseEvent) {
        delegate?.relayPool(self, didEose: event)
    }
}
