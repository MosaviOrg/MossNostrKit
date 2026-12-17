// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/EventKind.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

/// The raw integer kind of a Nostr event.
///
/// `EventKind` is a value type instead of an enum so known kinds can be added
/// in extensions without losing unknown values.
public struct EventKind: RawRepresentable, Codable, Equatable, Hashable {
    public typealias RawValue = Int

    public let rawValue: RawValue

    public init(rawValue: RawValue) {
        self.rawValue = rawValue
    }

    /// Creates a kind for a value that is not currently registered.
    ///
    /// This preserves the previous `EventKind.unknown(rawValue)` construction
    /// API while keeping unknown values lossless.
    public static func unknown(_ rawValue: RawValue) -> EventKind {
        EventKind(rawValue: rawValue)
    }

    /// For kind `n` such that `10000 <= n < 20000 || n == 0 || n == 3`,
    /// events are replaceable.
    public var isNonParameterizedReplaceable: Bool {
        switch rawValue {
        case 10000..<20000, 0, 3: return true
        default: return false
        }
    }

    /// For kind `n` such that `30000 <= n < 40000`, events are parameterized
    /// replaceable.
    public var isParameterizedReplaceable: Bool {
        (30000..<40000).contains(rawValue)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.init(rawValue: try container.decode(RawValue.self))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
