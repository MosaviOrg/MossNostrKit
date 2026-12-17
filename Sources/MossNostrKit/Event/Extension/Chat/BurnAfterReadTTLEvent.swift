import Foundation

/// A burn-after-reading TTL configuration event.
public final class BurnAfterReadTTLEvent: NostrEvent, ParameterizedReplaceableEvent, NIP44v2EncryptedWithPtagEvent {
    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    init(content: String = "", tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .burnAfterReadTTL, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }
}

extension EventCreate {
    public func CreateBurnAfterReadTTLEvent(
        withContent plaintext: String,
        toRecipient pubkey: String,
        identifier: String,
        tags t: [Tag] = [],
        signedBy keypair: KeyPair
    ) throws -> BurnAfterReadTTLEvent {
        let encryptedContent = try encrypt(plaintext: plaintext, privateKeyA: keypair.privateKeyHex, publicKeyB: pubkey)

        let tags = [Tag(name: .identifier, value: identifier)] + t

        return try BurnAfterReadTTLEvent(content: encryptedContent, tags: tags, signedBy: keypair)
    }
}
