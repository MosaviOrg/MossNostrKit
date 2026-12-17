import Foundation

public protocol NonParameterizedReplaceableEvent: NostrEvent {}
extension NonParameterizedReplaceableEvent {
    public func replaceableEventCoordinates(relayURL: URL? = nil) -> EventCoordinates? {
        guard kind.isNonParameterizedReplaceable else {
            return nil
        }

        return try? EventCoordinates(kind: kind, pubkey: pubkey, relayURL: relayURL)
    }
}
