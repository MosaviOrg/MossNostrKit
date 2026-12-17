// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/RelayPool.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import MossNostrKit
import Combine
import Foundation

private let lock = NSLock()

public class RelayPool: Observable {

    /// The set of relays.
    public private(set) var relays = Set<Relay>()

    /// The number of connected or connecting relays.
    public var connectableRelayCount: Int {
        relays.filter { $0.state == .connected || $0.state == .connecting }.count
    }

    /// A Publisher that publishes all events from all relays.
    @Published public private(set) var events = PassthroughSubject<RelayEvent, Never>()

    /// [subscriptionId: RelaySubOptions]
    private var subListeners: [SubscriptionId: RelaySubOptions] = [:]

    /// A delegate to receive events and state changes.
    public weak var delegate: RelayPoolDelegate?

    private var cancellable: AnyCancellable?

    private let queue = DispatchQueue(label: "com.nostr.relaypool")

    public convenience init(relayURLs: Set<URL> = [], delegate: RelayPoolDelegate? = nil) throws {
        try self.init(
            relays: Set(relayURLs.compactMap { try Relay(url: $0) }),
            delegate: delegate
        )
    }

    public init(relays: Set<Relay> = [], delegate: RelayPoolDelegate? = nil) {
        self.relays = relays
        self.delegate = delegate
        setUpRelays()
    }

    private func setUpRelays() {
        relays.forEach { setUpRelay($0) }
        updateEventsPublisher()
    }

    private func setUpRelay(_ relay: Relay) {
        relay.delegate = self
        relay.connect()
    }

    private func updateEventsPublisher() {
        let mergedEvents = Publishers.MergeMany(relays.map { $0.events })
        cancellable =
            mergedEvents
            .sink { [weak self] event in
                self?.events.send(event)
            }
    }

    // MARK: Pool Operation
    /// Adds a relay to the pool, if a matching one is not already there (based on relay URL).
    /// - Parameter relay: The relay to add to the pool.
    ///
    /// > Note: The relay will be automatically connected.
    public func add(relayURL: URL) throws {
        let relay = try Relay(url: relayURL)
        add(relay: relay)
    }
    public func add(relay: Relay) {
        guard !relays.contains(relay) else {
            NostrLog.info("Could not add relay because it was already in the pool: \(relay.url)")
            return
        }

        NostrLog.info("RelayPool add relay: \(relay.url)")
        relays.insert(relay)
        setUpRelay(relay)
        updateEventsPublisher()
    }

    /// Removes a relay from the pool, if a matching one is found (based on relay URL).
    /// - Parameter relay: The relay to remove from the pool.
    ///
    /// > Note: The relay connection will be automatically closed.
    public func remove(relayURL: URL) {
        removeRelay(withURL: relayURL)
        updateEventsPublisher()
    }
    public func remove(relay: Relay) {
        removeRelay(withURL: relay.url)
        updateEventsPublisher()
    }

    /// Removes a relay from the pool, if one with a matching URL is found.
    /// - Parameter relayURL: The relay URL to remove.
    ///
    /// > Note: The relay connection will be automatically closed.
    public func removeRelay(withURL relayURL: URL) {
        let matches = relays.filter { $0.url == relayURL }
        matches.forEach {
            NostrLog.info("RelayPool remove relay: \($0.url)")
            $0.disconnect()
            relays.remove($0)
        }
    }
}

extension RelayPool: RelayPoolProtocol {
    public var relayCount: Int {
        relays.count
    }

    public var isEmpty: Bool {
        relays.isEmpty
    }

    public var connectedRelayCount: Int {
        relays.filter { $0.state == .connected }.count
    }

    public var unavailableRelayCount: Int {
        relays.filter { $0.state == .unavailable }.count
    }

    public func forEachRelay(_ body: (any RelayProtocol) -> Void) {
        relays.forEach { body($0) }
    }
}

// MARK: RelayOperation
extension RelayPool: RelayOperating {
    /// Attempts to connect to all of the relays.
    public func connect() {
        relays.forEach { $0.connect() }
    }

    /// Attempts to disconnect from all of the relays.
    public func disconnect() {
        relays.forEach { $0.disconnect() }
    }

    public func reconnect() {
        relays.forEach { $0.reconnect() }
    }

    /// Sends a request to the relays.
    /// - Parameter request: The request to send
    public func send(request: RequestMsg) {
        relays.forEach { try? $0.send(request: request) }
    }

    /// Subscribes to all of the relays using the supplied ``Filter``.
    /// - Parameters:
    ///   - filter: The filter to subscribe to.
    ///   - subscriptionId: The subscription id. If you do not supply one, a random one will be created and returned.
    /// - Returns: The subscription id.
    @discardableResult
    public func subscribe(with filters: [Filter], subscriptionId: String = UUID().uuidString) -> String {
        setSubListeners(subscriptionId: subscriptionId, relaySubOptions: RelaySubOptions())

        relays.forEach {
            do {
                try $0.subscribe(with: filters, subscriptionId: subscriptionId)
            } catch RelayRequestError.emptyFilters, RelayRequestError.notConnected {
                // Report a failed end-of-stream result.
                let event = RelayEoseEvent(subscriptionId: subscriptionId, relayURL: $0.url, error: RelayRequestError.notConnected)
                $0.delegate?.relay($0, didEose: event)
            } catch {
                NostrLog.error("An error occurred while subscribing to a relay (\($0.url)) with a filter: \(error)")
                // Report a failed end-of-stream result.
                let event = RelayEoseEvent(subscriptionId: subscriptionId, relayURL: $0.url, error: error)
                $0.delegate?.relay($0, didEose: event)
            }
        }
        return subscriptionId
    }

    /// Attempts to close subscriptions with all relays with the supplied subscription id.
    /// - Parameter subscriptionId: The subscription id to close subscriptions for.
    public func closeSubscription(with subscriptionId: String) {
        removeSubListeners(subscriptionId: subscriptionId)
        relays.forEach {
            do {
                try $0.closeSubscription(with: subscriptionId)
            } catch {
                NostrLog.error("An error occurred while closing a subscription with a relay (\($0.url)) with subscription id: \(subscriptionId): \(error)")
            }
        }
    }

    /// Publishes an event to the relays.
    /// - Parameter event: The ``NostrEvent`` to publish
    public func publishEvent(_ event: NostrEvent) {
        relays.forEach {
            do {
                try $0.publishEvent(event)
            } catch RelayRequestError.notConnected {
                // Report the failed delivery.
                let relaySendEvent = RelaySendEvent(eventId: event.id, relayURL: $0.url, success: false, message: "notConnected")
                $0.delegate?.relay($0, didSendEvent: relaySendEvent)
            } catch {
                NostrLog.error("An error occurred while publishing an event to a relay (\($0.url)): \(error)")
                // Report the failed delivery.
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
                // Report the failed batch delivery.
                let relaySendEvent = RelaySendEvent(eventId: firstEvent.id, relayURL: $0.url, success: false, message: "notConnected")
                $0.delegate?.relay($0, didSendEvent: relaySendEvent)
            } catch {
                NostrLog.error("An error occurred while publishing events to a relay (\($0.url)): \(error)")
                // Report the failed batch delivery.
                let relaySendEvent = RelaySendEvent(eventId: firstEvent.id, relayURL: $0.url, success: false, message: error.localizedDescription)
                $0.delegate?.relay($0, didSendEvent: relaySendEvent)
            }
        }
    }

    /// Records a locally published event so a subscription does not process it again.
    public func recordPublishedEvent(subscriptionId: String, eventId: String) {
        queue.sync {
            guard let subOptions = subListeners[subscriptionId] else {
                return
            }
            subOptions.checkAndAddEvent(with: eventId)
        }
    }

    // MARK: private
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

extension RelayPool: RelayDelegate {
    public func relayStateDidChange(_ relay: Relay, state: Relay.State) {
        delegate?.relayStateDidChange(relay, state: state)
    }

    public func relay(_ relay: Relay, didReceive event: RelayEvent) {
        if hasSameEvent(subscriptionId: event.subscriptionId, eventId: event.event.id) {
            return
        }
        delegate?.relayPool(self, didReceive: event)
    }

    public func relay(_ relay: Relay, didSendEvent event: RelaySendEvent) {
        delegate?.relayPool(self, didSendEvent: event)
    }

    public func relay(_ relay: Relay, didEose event: RelayEoseEvent) {
        delegate?.relayPool(self, didEose: event)
    }

    public func prepareRequest(url: URL) -> URLRequest? {
        return delegate?.prepareRequest(url: url)
    }
}
