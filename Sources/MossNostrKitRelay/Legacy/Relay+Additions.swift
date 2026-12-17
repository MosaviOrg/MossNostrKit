// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Relay.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation
import MossNostrKit

// MARK: - Hashable
extension Relay: Hashable {
    public static func == (lhs: Relay, rhs: Relay) -> Bool {
        lhs.url == rhs.url
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(url)
    }
}

// MARK: - Comparable
extension Relay: Comparable {
    public static func < (lhs: Relay, rhs: Relay) -> Bool {
        lhs.url.absoluteString < rhs.url.absoluteString
    }
}

extension Relay: CustomStringConvertible {
    public var description: String {
        return "Relay: \(url.absoluteString) state: \(state)"
    }
}

extension Relay: RelayProtocol {}
