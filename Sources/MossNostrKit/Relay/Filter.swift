// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Filter.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

/// A filter used to subscribe to events from relays.
///
/// See [NIP-01](https://github.com/nostr-protocol/nips/blob/master/01.md#communication-between-clients-and-relays).
public struct Filter: Codable, Hashable, Equatable {
    /// Event IDs or prefixes.
    public let ids: [String]?

    /// Public keys or prefixes that event authors must match.
    public let authors: [String]?

    /// Event kind numbers.
    public let kinds: [Int]?

    /// Event IDs referenced by an `e` tag.
    public let events: [String]?

    /// Public keys referenced by a `p` tag.
    public let pubkeys: [String]?

    /// The earliest event timestamp to include.
    public var since: Int?

    /// The latest event timestamp to include.
    public var until: Int?

    /// The maximum number of events to return.
    public var limit: Int?

    /// Values referenced by a `d` tag.
    public var identifier: [String]?

    /// Values referenced by an `i` tag.
    public var externalIdentifier: [String]?

    /// Values referenced by a `k` tag.
    public var k: [String]?

    private enum CodingKeys: String, CodingKey {
        case ids
        case authors
        case kinds
        case events = "#e"
        case pubkeys = "#p"
        case identifier = "#d"
        case externalIdentifier = "#i"
        case since
        case until
        case limit
        case k = "#k"
    }

    /// Creates a relay filter.
    ///
    /// Event IDs and public keys must use their hexadecimal representation.
    public init(
        ids: [String]? = nil,
        authors: [String]? = nil,
        kinds: [Int]? = nil,
        events: [String]? = nil,
        pubkeys: [String]? = nil,
        identifier: [String]? = nil,
        externalIdentifier: [String]? = nil,
        k: [String]? = nil,
        since: Int? = nil,
        until: Int? = nil,
        limit: Int? = nil
    ) {
        self.ids = ids
        self.authors = authors
        self.kinds = kinds
        self.events = events
        self.pubkeys = pubkeys
        self.identifier = identifier
        self.externalIdentifier = externalIdentifier
        self.k = k
        self.since = since
        self.until = until
        self.limit = limit
    }

}

extension Filter: CustomStringConvertible {
    public var description: String {
        toJsonString() ?? "Filter: <invalid>"
    }
}
