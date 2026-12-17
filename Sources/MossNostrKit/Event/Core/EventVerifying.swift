// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/EventVerifying.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

public enum EventVerifyingError: Error, CustomStringConvertible {
    case invalidId
    case unsignedEvent

    public var description: String {
        switch self {
        case .invalidId: return "The id property did not match the calculated id."
        case .unsignedEvent: return "The event is not signed."
        }
    }
}

public protocol EventVerifying: SignatureVerifying {}
extension EventVerifying {

    /// Verifies the identifier and the signature of a ``NostrEvent``
    public func verifyEvent(_ event: NostrEvent) throws {
        guard event.id == event.calculatedId else {
            throw EventVerifyingError.invalidId
        }
        guard let signature = event.signature else {
            throw EventVerifyingError.unsignedEvent
        }
        try verifySignature(signature, for: event.id, withPublicKey: event.pubkey)
    }
}
