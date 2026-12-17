import Foundation

public struct ContactListContent: Codable {
    let pubkey: String
    var alias: String?
    var remark: String?
    var tags: [String]?

    enum CodingKeys: String, CodingKey {
        case pubkey
        case alias
        case remark
        case tags
    }

    init(pubkey: String, alias: String? = nil, remark: String? = nil, tags: [String]? = nil) {
        self.pubkey = pubkey
        self.alias = alias
        self.remark = remark
        self.tags = tags
    }
}

/// A contact list.

public class ContactListEvent: ApplicationSpecificDataEvent {
    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    init(content: String = "", createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        let tags = [Tag(name: .identifier, value: CONTACT_LIST_IDENTIFIER_NAME)]
        try super.init(content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    /// Returns the contact list stored in the content.
    func list(using keypair: KeyPair) throws -> [ContactListContent] {
        let decryptedContentStr = try decryptedContent(using: keypair)
        let result = try decryptedContentStr.parse(to: [ContactListContent].self)
        return result
    }
}

extension EventCreate {
    /// Creates a contact list event.
    /// - Parameters:
    ///   - recipient: pubkey hex string
    public func CreateContactList(content: [ContactListContent], signedBy keypair: KeyPair) throws -> ContactListEvent {
        guard let contentString = content.toJsonString() else {
            throw EventCreatingError.invalidInput
        }
        let encryptedContent = try encrypt(plaintext: contentString, privateKeyA: keypair.privateKeyHex, publicKeyB: keypair.publicKeyHex)

        return try ContactListEvent(content: encryptedContent, signedBy: keypair)
    }
}
