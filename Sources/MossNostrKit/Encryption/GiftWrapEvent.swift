// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Events/GiftWrap/GiftWrapEvent.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

/// gift wrap event
/// https://github.com/nostr-protocol/nips/blob/master/59.md
public class GiftWrapEvent: NostrEvent, NIP44v2EncryptedWithPtagEvent, EventVerifying {
    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    init(content: String = "", tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .giftWrap, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    public func unwrappedSeal(using keypair: KeyPair) throws -> SealEvent {
        let unwrappedContent = try decryptedContent(using: keypair)
        let seal = try unwrappedContent.parse(to: SealEvent.self)
        // Verify the seal signature.
        try verifyEvent(seal)
        return seal
    }
    public func unsealedRumor(using keypair: KeyPair) throws -> NostrEvent {
        let seal = try unwrappedSeal(using: keypair)
        let rumor = try seal.unsealedRumor(using: keypair)
        return rumor
    }
}

public enum GiftWrapError: Error {
    case decryptionFailed
    case jsonDecodingFailed
    case keypairGenerationFailed
    case pubkeyInvalid
    case utf8EncodingFailed
}

extension EventCreate {
    public func CreateGiftWrap(
        withRumor rumor: NostrEvent,
        toRecipient pubkey: String,
        k: EventKind? = nil,
        tags: [Tag] = [],
        createdAt: Int64? = nil,
        signedBy keypair: KeyPair,
        randomKeypair: KeyPair? = nil
    ) throws -> GiftWrapEvent {
        let seal = try CreateSeal(withRumor: rumor, toRecipient: pubkey, signedBy: keypair)
        let _createdAt = createdAt ?? rumor.createdAt

        return try CreateGiftWrap(withSeal: seal, toRecipient: pubkey, k: k, tags: tags, createdAt: _createdAt, randomKeypair: randomKeypair)
    }

    public func CreateGiftWrap(
        withSeal seal: SealEvent,
        toRecipient pubkey: String,
        k: EventKind? = nil,
        tags: [Tag] = [],
        createdAt: Int64 = Int64(Date().timeIntervalSince1970),
        randomKeypair: KeyPair? = nil
    ) throws -> GiftWrapEvent {
        guard let randomKeypair = randomKeypair ?? KeyPair() else {
            throw GiftWrapError.keypairGenerationFailed
        }

        guard let sealString = seal.toJsonString() else {
            throw GiftWrapError.jsonDecodingFailed
        }
        let recipientTag = Tag.pubkey(pubkey)
        var t = [recipientTag]
        if let k {
            t.append(Tag.kind(k))
        }
        t += tags

        let encryptedSeal = try encrypt(plaintext: sealString, privateKeyA: randomKeypair.privateKeyHex, publicKeyB: pubkey)
        return try GiftWrapEvent(content: encryptedSeal, tags: t, createdAt: createdAt, signedBy: randomKeypair)
    }
}
