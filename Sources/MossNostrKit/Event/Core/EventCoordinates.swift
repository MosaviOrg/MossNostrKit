// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Events/Tags/EventCoordinates.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

enum EventCoordinatesError: Error {
    case invalidInput
}

public struct EventCoordinates: Equatable {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.tag == rhs.tag
    }

    /// The tag representation of these replaceable event coordinates.
    let tag: Tag

    /// Initializes coordinates to a replaceable event from a ``Tag``.
    /// For a parameterized replaceable event, a tag value of `<kind integer>:<32-bytes lowercase hex of a pubkey>:<d tag value>` is expected.
    /// For a non-parameterized replaceable event, a tag value of `<kind integer>:<32-bytes lowercase hex of a pubkey>:` is expected.
    ///
    /// Returns `nil` if the tag is not a replaceable event tag or if the tag value does not have at least two ":" colon separators.
    init?(eventCoordinatesTag: Tag) {
        guard eventCoordinatesTag.name == TagName.eventCoordinates.rawValue else {
            return nil
        }

        let split = eventCoordinatesTag.value.split(separator: ":", omittingEmptySubsequences: false)

        guard split.count >= 3 else {
            return nil
        }

        self.tag = eventCoordinatesTag
    }

    /// Initializes coordinates to a replaceable event.
    /// Returns nil if the kind is not a replaceable event kind.
    /// - Parameters:
    ///   - kind: The ``EventKind`` of the referenced replaceable event.
    ///   - pubkey: The pubkey that signed the referenced replaceable event.
    ///   - identifier: The identifier of the referenced replaceable event. Must be `nil` if `kind.isNonParameterizedReplaceable` is `true`. Must not be `nil` if `kind.isParameterizedReplaceable` is `true`.
    ///   - relayURL: A relay in which the referenced replaceable event could be found.
    init?(kind: EventKind, pubkey: String, identifier: String? = nil, relayURL: URL? = nil) throws {
        guard (kind.isParameterizedReplaceable && identifier != nil) || (kind.isNonParameterizedReplaceable && identifier == nil) else {
            throw EventCoordinatesError.invalidInput
        }

        let otherParameters: [String]
        if let relayURL, let validatedURL = relayURL.normalize() {
            otherParameters = [validatedURL.absoluteString]
        } else {
            otherParameters = []
        }

        self.init(
            eventCoordinatesTag: Tag(
                name: .eventCoordinates,
                value: "\(kind.rawValue):\(pubkey):\(identifier ?? "")",
                otherParameters: otherParameters
            )
        )
    }

    public var value: String {
        tag.value
    }
}
