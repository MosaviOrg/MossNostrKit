import Foundation

/// Tracks one-shot publish completions, Relay failures, and timeouts.
final class PublishCompletionStore<Success> {
    typealias EventId = String
    typealias Completion = (Result<Success, CommonRelayPoolError>) -> Void

    private struct PendingPublish {
        let completion: Completion
        let timer: DispatchSourceTimer
        var failedCount: Int
    }

    private let queue: DispatchQueue
    private let publishTimeout: TimeInterval
    private let completedRetention: TimeInterval
    private let queueKey = DispatchSpecificKey<Void>()

    private var pendingPublishes: [EventId: PendingPublish] = [:]
    private var completedEventIds: [EventId: Date] = [:]

    init(
        queue: DispatchQueue,
        publishTimeout: TimeInterval,
        completedRetention: TimeInterval? = nil
    ) {
        self.queue = queue
        self.publishTimeout = publishTimeout
        self.completedRetention = completedRetention ?? max(publishTimeout, 1)
        queue.setSpecific(key: queueKey, value: ())
    }

    deinit {
        syncOnQueue {
            pendingPublishes.values.forEach { $0.timer.cancel() }
            pendingPublishes.removeAll()
            completedEventIds.removeAll()
        }
    }

    func register(eventId: EventId, completion: @escaping Completion) {
        syncOnQueue {
            pruneCompletedEvents()
            if let previous = pendingPublishes.removeValue(forKey: eventId) {
                previous.timer.cancel()
                NostrLog.debug("PublishCompletionStore replaced pending event: \(eventId)")
            }
            completedEventIds.removeValue(forKey: eventId)

            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(deadline: .now() + publishTimeout)
            timer.setEventHandler { [weak self] in
                self?.handleTimeout(eventId: eventId)
            }
            pendingPublishes[eventId] = PendingPublish(
                completion: completion,
                timer: timer,
                failedCount: 0
            )
            timer.resume()
        }
    }

    func completeSuccess(eventId: EventId, value: Success) {
        finish(eventId: eventId, result: .success(value), source: "Relay callback")
    }

    /// Returns `true` only when the failure belongs to a pending publish.
    @discardableResult
    func recordFailure(eventId: EventId, connectableRelayCount: Int, message: String) -> Bool {
        let outcome: (Completion?, Bool) = syncOnQueue {
            pruneCompletedEvents()
            guard var pending = pendingPublishes[eventId] else {
                logLateEventIfNeeded(eventId: eventId, source: "Relay callback")
                return (nil, false)
            }

            pending.failedCount += 1
            if pending.failedCount >= connectableRelayCount {
                let completion = removePendingPublish(
                    eventId: eventId,
                    markCompleted: true
                )?.completion
                return (completion, true)
            }

            pendingPublishes[eventId] = pending
            return (nil, true)
        }

        outcome.0?(.failure(.reject(message: message)))
        return outcome.1
    }

    private func handleTimeout(eventId: EventId) {
        finish(eventId: eventId, result: .failure(.timeout), source: "timeout")
    }

    private func finish(
        eventId: EventId,
        result: Result<Success, CommonRelayPoolError>,
        source: String
    ) {
        let completion: Completion? = syncOnQueue {
            pruneCompletedEvents()
            guard let pending = removePendingPublish(eventId: eventId, markCompleted: true) else {
                logLateEventIfNeeded(eventId: eventId, source: source)
                return nil
            }
            return pending.completion
        }
        completion?(result)
    }

    private func removePendingPublish(eventId: EventId, markCompleted: Bool) -> PendingPublish? {
        guard let pending = pendingPublishes.removeValue(forKey: eventId) else {
            return nil
        }
        pending.timer.cancel()
        if markCompleted {
            completedEventIds[eventId] = Date()
        }
        return pending
    }

    private func logLateEventIfNeeded(eventId: EventId, source: String) {
        guard completedEventIds[eventId] != nil else { return }
        NostrLog.debug("PublishCompletionStore ignored late \(source) for event: \(eventId)")
    }

    private func pruneCompletedEvents(now: Date = Date()) {
        completedEventIds = completedEventIds.filter {
            now.timeIntervalSince($0.value) < completedRetention
        }
    }

    private func syncOnQueue<T>(_ block: () -> T) -> T {
        if DispatchQueue.getSpecific(key: queueKey) != nil {
            return block()
        }
        return queue.sync(execute: block)
    }
}
