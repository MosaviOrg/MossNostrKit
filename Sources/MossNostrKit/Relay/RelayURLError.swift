// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/RelayURLValidating.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

/// Errors produced when validating a relay URL.
public enum RelayURLError: Error, CustomStringConvertible {
    /// The URL scheme is not supported.
    case invalidScheme

    /// The URL host is empty.
    case emptyHost

    public var description: String {
        switch self {
        case .invalidScheme:
            return "The provided scheme was invalid."
        case .emptyHost:
            return "The provided host is empty."
        }
    }
}
