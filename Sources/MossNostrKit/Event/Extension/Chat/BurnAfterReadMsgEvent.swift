import Foundation

/// A burn-after-reading message event.
public final class BurnAfterReadMsgEvent: NostrEvent, NIP04Encrypting, MessageEventOfDM {

    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    init(content: String, tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .burnAfterReadMsg, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }
}

extension EventCreate {
    public func CreateBurnAfterReadMsg(
        withContent content: String,
        toRecipient pubkey: String,
        tags: [Tag]? = nil,
        createdAt: Int64 = Int64(Date().timeIntervalSince1970),
        signedBy keypair: KeyPair
    ) throws -> BurnAfterReadMsgEvent {
        guard let encryptedMessage = try? encrypt(content: content, privateKey: keypair.privateKeyHex, publicKey: pubkey) else {
            throw EventCreatingError.invalidInput
        }

        let recipientTag = Tag.pubkey(pubkey)
        var t = [recipientTag]
        if let tags {
            t += tags
        }
        return try BurnAfterReadMsgEvent(content: encryptedMessage, tags: t, createdAt: createdAt, signedBy: keypair)
    }
}
