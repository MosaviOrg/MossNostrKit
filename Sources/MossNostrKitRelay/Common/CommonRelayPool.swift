import Combine
import Foundation
import MossNostrKit

/// A common facade over SDK-owned and externally managed Relay pools.
public final class CommonRelayPool {
    public typealias EventSenderCompletion = (Result<RelaySendEvent, CommonRelayPoolError>) -> Void

    public private(set) var relayPool: (any RelayPoolProtocol)?

    public var isEmpty: Bool {
        relayPool?.isEmpty != false
    }

    @Published public private(set) var subscribeEvents = PassthroughSubject<RelayEvent, Never>()
    @Published public private(set) var didSendEvent = PassthroughSubject<RelaySendEvent, Never>()
    @Published public private(set) var didEoseEvent = PassthroughSubject<RelayEoseEvent, Never>()
    @Published public private(set) var relayStateChanged = PassthroughSubject<any RelayProtocol, Never>()

    let configuration: CommonRelayPoolConfiguration
    let queue = DispatchQueue(label: "com.commonRelayPool.queue", qos: .utility)
    let publishCompletionStore: PublishCompletionStore<RelaySendEvent>

    private var legacyRelayPool: RelayPool? {
        relayPool as? RelayPool
    }

    public init(configuration: CommonRelayPoolConfiguration = CommonRelayPoolConfiguration()) {
        self.configuration = configuration
        self.publishCompletionStore = PublishCompletionStore(
            queue: queue,
            publishTimeout: configuration.publishTimeout
        )
        NostrLog.info("CommonRelayPool initialized")
    }

    deinit {
        legacyRelayPool?.disconnect()
        NostrLog.info("CommonRelayPool deinitialized")
    }

    /// Connects a pool of Relay clients whose WebSocket lifecycle is owned by the SDK.
    public func connectRelayPool(urls: [URL]) throws {
        guard isEmpty else { return }

        let relayPool = try RelayPool(relayURLs: Set(urls), delegate: self)
        relayPool.connect()
        self.relayPool = relayPool
    }

    /// Adds Relay clients when the facade is using the SDK-owned pool.
    public func addRelay(with urls: [URL]) throws {
        guard let relayPool = legacyRelayPool else {
            NostrLog.info("CommonRelayPool ignored addRelay in external mode")
            return
        }

        try urls.forEach { try relayPool.add(relayURL: $0) }
    }

    /// Removes Relay clients when the facade is using the SDK-owned pool.
    public func removeRelay(with urls: [URL]) {
        guard let relayPool = legacyRelayPool else {
            NostrLog.info("CommonRelayPool ignored removeRelay in external mode")
            return
        }

        urls.forEach { relayPool.remove(relayURL: $0) }
    }

    /// Disconnects and removes all SDK-owned Relay clients.
    public func removeAllRelays() {
        guard let relayPool = legacyRelayPool else {
            NostrLog.info("CommonRelayPool ignored removeAllRelays in external mode")
            return
        }

        relayPool.disconnect()
        self.relayPool = nil
    }

    /// Binds the facade to a host-owned WebSocket transport.
    public func connectExternalRelay(transport: any ExternalRelayTransport) throws {
        guard isEmpty else { return }

        let relay = try ExternalRelay(transport: transport)
        relayPool = ExternalRelayPool(relays: [relay], delegate: self)
    }

    /// Publishes one event and completes after the first success or the terminal failure.
    public func publishEvent(_ event: NostrEvent, with completion: EventSenderCompletion? = nil) {
        guard let relayPool, !relayPool.isEmpty else {
            completion?(.failure(.emptyRelay))
            return
        }

        if let completion {
            publishCompletionStore.register(eventId: event.id, completion: completion)
        }
        relayPool.publishEvent(event)
    }

    public func publishEventAsync(_ event: NostrEvent) async throws -> RelaySendEvent {
        try await withCheckedThrowingContinuation { continuation in
            publishEvent(event) { result in
                continuation.resume(with: result)
            }
        }
    }

    /// Publishes a batch and tracks its result by the first event identifier.
    public func publishEvents(_ events: [NostrEvent], with completion: EventSenderCompletion? = nil) {
        guard let relayPool, !relayPool.isEmpty else {
            completion?(.failure(.emptyRelay))
            return
        }
        guard let event = events.first else {
            completion?(.failure(.emptyEvent))
            return
        }

        if let completion {
            publishCompletionStore.register(eventId: event.id, completion: completion)
        }
        relayPool.publishEvents(events)
    }

    /// Records a locally published event to avoid processing it again in a subscription.
    public func recordPublishedEvent(subscriptionId: String, eventId: String) {
        relayPool?.recordPublishedEvent(subscriptionId: subscriptionId, eventId: eventId)
    }
}
