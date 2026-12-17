import Foundation

public protocol ParameterizedReplaceableEvent: NostrEvent {}
public extension ParameterizedReplaceableEvent {
    /// The identifier of the event. For parameterized replaceable events, this identifier remains stable across replacements.
    /// This identifier is represented by the "d" tag, which is distinctly different from the `id` field on ``NostrEvent``.
    var identifier: String? {
        firstValueForTagName(.identifier)
    }

    func replaceableEventCoordinates(relayURL: URL? = nil) -> EventCoordinates? {
        guard kind.isParameterizedReplaceable, let identifier else {
            return nil
        }

        return try? EventCoordinates(kind: kind, pubkey: pubkey, identifier: identifier, relayURL: relayURL)
    }
}
