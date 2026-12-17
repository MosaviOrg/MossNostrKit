import Foundation

public class ApplicationSpecificDataEvent: NostrEvent, ParameterizedReplaceableEvent, NIP44v2Encrypting {
    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    init(content: String = "", tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .applicationSpecificData, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    /// Decrypts content using the current user's private and public keys.
    /// - Parameter keypair: KeyPair
    func decryptedContent(using keypair: KeyPair) throws -> String {
        let myPubkey = keypair.publicKeyHex

        let decryptedContentStr = try decrypt(payload: content, privateKeyA: keypair.privateKeyHex, publicKeyB: myPubkey)
        return decryptedContentStr
    }
}
