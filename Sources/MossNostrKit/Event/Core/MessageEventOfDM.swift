public protocol MessageEventOfDM: MessageEvent, NIP04Encrypting {
    func copy() -> Self
}

extension MessageEventOfDM {
    public func copy() -> Self {
        return Self(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    /// Decrypts a standard NIP-04 message payload for either the sender or recipient.
    ///
    /// Application-specific payload formats should be handled by their corresponding event types.
    public func decryptNIP04Content(using keyPair: KeyPair) throws -> String {
        let counterpartPubkey: String?
        if pubkey == keyPair.publicKeyHex {
            counterpartPubkey = firstValueForTagName(.pubkey)
        } else {
            counterpartPubkey = pubkey
        }

        guard let counterpartPubkey else {
            throw NIP04EncryptingError.pubkeyInvalid
        }

        return try decrypt(
            encryptedContent: content,
            privateKey: keyPair.privateKeyHex,
            publicKey: counterpartPubkey
        )
    }
}
