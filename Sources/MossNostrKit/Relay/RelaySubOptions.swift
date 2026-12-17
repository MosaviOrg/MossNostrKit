import Foundation

/// Tracks events already received for a relay subscription.
public class RelaySubOptions {
    private var knownIds: Set<String> = []

    public init() {}

    /// Returns `true` when the event ID was already recorded.
    @discardableResult
    public func checkAndAddEvent(with id: String) -> Bool {
        let (inserted, _) = knownIds.insert(id)
        return !inserted
    }
}
