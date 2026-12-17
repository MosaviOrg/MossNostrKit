import Foundation

/// An event that contains an encrypted message.
///
/// > Note: [NIP-04 Specification](https://github.com/nostr-protocol/nips/blob/master/04.md)
public final class DirectMessageEvent: NostrEvent, NIP04Encrypting, MessageEventOfDM {

    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    init(content: String, tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .directMessage, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }
}

extension EventCreate {
    /// Creates a ``DirectMessageEvent`` (kind 4) and signs it with the provided ``Keypair``.
    /// - Parameters:
    ///   - content: The content of the text note.
    ///   - toRecipient: The PublicKey of the recipient.
    ///   - keypair: The Keypair to sign with.
    /// - Returns: The signed ``DirectMessageEvent``.
    ///
    /// See [NIP-04 - Direct Message](https://github.com/nostr-protocol/nips/blob/master/04.md)
    public func CreateDirectMessage(
        withContent content: String,
        toRecipient pubkey: String,
        tags: [Tag]? = nil,
        createdAt: Int64 = Int64(Date().timeIntervalSince1970),
        signedBy keypair: KeyPair
    ) throws -> DirectMessageEvent {
        guard let encryptedMessage = try? encrypt(content: content, privateKey: keypair.privateKeyHex, publicKey: pubkey) else {
            throw EventCreatingError.invalidInput
        }

        let recipientTag = Tag.pubkey(pubkey)
        var t = [recipientTag]
        if let tags {
            t += tags
        }
        return try DirectMessageEvent(content: encryptedMessage, tags: t, createdAt: createdAt, signedBy: keypair)
    }
}
