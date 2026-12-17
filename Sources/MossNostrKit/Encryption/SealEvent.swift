// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Events/GiftWrap/SealEvent.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

/// See [NIP-59 - Gift Wrap](https://github.com/nostr-protocol/nips/blob/master/59.md).
public final class SealEvent: NostrEvent, NIP44v2Encrypting {
    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    public init(content: String, tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970 - TimeInterval.random(in: 0...172800)), signedBy keypair: KeyPair) throws {
        try super.init(kind: .seal, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    /// Decrypts the event content.
    /// - Parameter keypair: KeyPair
    func decryptedContent(using keypair: KeyPair) throws -> String {
        let decryptedContentStr = try decrypt(payload: content, privateKeyA: keypair.privateKeyHex, publicKeyB: pubkey)
        return decryptedContentStr
    }

    public func unsealedRumor(using keypair: KeyPair) throws -> NostrEvent {
        let unsealedRumor = try decryptedContent(using: keypair)
        let rumor = try unsealedRumor.parse(to: NostrEvent.self)
        // The rumor and seal must have the same public key.
        guard rumor.pubkey == pubkey else {
            throw SealEventError.pubkeyInvalid
        }
        return rumor
    }
}

public enum SealEventError: Error {
    case decryptionFailed
    case jsonDecodingFailed
    case pubkeyInvalid
    case sealSignedEvent
    case utf8EncodingFailed
}

extension EventCreate {
    func CreateSeal(
        withRumor rumor: NostrEvent,
        toRecipient recipient: String,
        createdAt: Int64 = Int64(Date().timeIntervalSince1970 - TimeInterval.random(in: 0...172800)),
        signedBy keypair: KeyPair
    ) throws -> SealEvent {
        guard rumor.isRumor else {
            throw SealEventError.sealSignedEvent
        }
        guard let rumorString = rumor.toJsonString() else {
            throw SealEventError.jsonDecodingFailed
        }
        let encryptedRumor = try encrypt(plaintext: rumorString, privateKeyA: keypair.privateKeyHex, publicKeyB: recipient)
        return try SealEvent(content: encryptedRumor, createdAt: createdAt, signedBy: keypair)
    }
}
