import Foundation
import MossNostrKit

public enum RelaySubscribeError: Error {
    case missingRelayPool

    public var description: String {
        switch self {
        case .missingRelayPool:
            return "Missing relayPool. Please config relayPool first."
        }
    }
}

/// A reusable, debounced Relay subscription lifecycle.
open class EventSubscriber {
    public var filters: [Filter] = []
    public let subId: String

    private enum State {
        case subscribed
        case unsubscribed
    }

    private var relayPool: (any RelayPoolProtocol)?
    private var state: State = .unsubscribed
    private let debouncer: RelaySubscriptionDebouncer

    public init(subId: String, debounceInterval: TimeInterval = 0.5) {
        self.subId = subId
        self.debouncer = RelaySubscriptionDebouncer(interval: debounceInterval)
    }

    deinit {
        try? unsubscribe()
    }

    /// Sets the pool used by subsequent subscription operations.
    public func config(relayPool: any RelayPoolProtocol) {
        self.relayPool = relayPool
    }

    /// Replaces the active filters after the debounce interval.
    public func subscribe(filters: [Filter]) throws {
        guard relayPool != nil else {
            throw RelaySubscribeError.missingRelayPool
        }
        guard !filters.isEmpty else { return }

        self.filters = filters
        debouncer.debounce { [weak self] in
            guard let self, let relayPool = self.relayPool else { return }
            self.state = .subscribed
            relayPool.subscribe(with: self.filters, subscriptionId: self.subId)
        }
    }

    /// Replays the current subscription on one Relay after it reconnects.
    public func reSubscribe(on relay: any RelayProtocol) throws {
        guard !filters.isEmpty else { return }
        try relay.subscribe(with: filters, subscriptionId: subId)
    }

    /// Cancels pending work and closes the active subscription.
    public func unsubscribe() throws {
        debouncer.cancel()
        guard state == .subscribed else { return }
        guard let relayPool else {
            throw RelaySubscribeError.missingRelayPool
        }

        state = .unsubscribed
        relayPool.closeSubscription(with: subId)
    }
}

private final class RelaySubscriptionDebouncer {
    private var workItem: DispatchWorkItem?
    private let interval: TimeInterval
    private let queue: DispatchQueue

    init(interval: TimeInterval, queue: DispatchQueue = .main) {
        self.interval = interval
        self.queue = queue
    }

    func debounce(_ block: @escaping () -> Void) {
        workItem?.cancel()
        let workItem = DispatchWorkItem(block: block)
        self.workItem = workItem
        queue.asyncAfter(deadline: .now() + interval, execute: workItem)
    }

    func cancel() {
        workItem?.cancel()
        workItem = nil
    }
}
