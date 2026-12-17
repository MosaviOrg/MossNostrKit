import Combine
import Foundation
import MossNostrKit

/// Creates short-lived subscriptions for one-off Relay fetches.
public final class EventSubWithTimeout {
    public typealias EventCompletion = () -> Void

    public static let DEFAULT_EOSE_TIMEOUT: TimeInterval = 3

    private let relayPool: CommonRelayPool
    private let eoseTimeout: TimeInterval
    private var subListeners: [SubscriptionId: (completion: EventCompletion, cancellable: AnyCancellable)] = [:]

    public init(
        relayPool: CommonRelayPool,
        eoseTimeout: TimeInterval = EventSubWithTimeout.DEFAULT_EOSE_TIMEOUT
    ) {
        self.relayPool = relayPool
        self.eoseTimeout = eoseTimeout
    }

    deinit {
        cancel()
    }

    /// Cancels every active subscription.
    public func cancel() {
        unsubscribeAll()
    }

    /// Starts a subscription and closes it after the configured timeout.
    public func subscribe(
        filters: [Filter],
        completion: @escaping EventCompletion
    ) -> PassthroughSubject<NostrEvent, Never>? {
        sub(filters: filters, completion: completion)
    }

    /// Starts a subscription and closes it after the configured timeout.
    public func sub(
        filters: [Filter],
        completion: @escaping EventCompletion
    ) -> PassthroughSubject<NostrEvent, Never>? {
        guard let relayPool = relayPool.relayPool else {
            NostrLog.error("EventSubWithTimeout cannot subscribe without a Relay pool")
            return nil
        }

        let subject = PassthroughSubject<NostrEvent, Never>()
        let subId = "with-timeout" + UUID().uuidString
        let cancellable = observeEvents(subId: subId, subject: subject)

        subListeners[subId] = (completion: completion, cancellable: cancellable)
        relayPool.subscribe(with: filters, subscriptionId: subId)
        scheduleUnsubscribe(subId: subId)
        return subject
    }

    private func observeEvents(
        subId: String,
        subject: PassthroughSubject<NostrEvent, Never>
    ) -> AnyCancellable {
        relayPool.subscribeEvents
            .filter { $0.subscriptionId == subId }
            .map(\.event)
            .eraseToAnyPublisher()
            .subscribe(subject)
    }

    private func scheduleUnsubscribe(subId: String) {
        DispatchQueue.main.asyncAfter(
            deadline: .now() + .milliseconds(Int(eoseTimeout * 1_000))
        ) { [weak self] in
            guard let self else { return }

            if let (completion, _) = self.subListeners[subId] {
                completion()
            }
            self.subListeners.removeValue(forKey: subId)
            self.relayPool.relayPool?.closeSubscription(with: subId)
        }
    }

    private func unsubscribeAll() {
        for (subId, _) in subListeners {
            relayPool.relayPool?.closeSubscription(with: subId)
        }
        subListeners.removeAll()
    }
}
