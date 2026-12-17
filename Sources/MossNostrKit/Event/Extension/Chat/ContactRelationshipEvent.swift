import Foundation

public struct ContactRelationshipContent: Codable {
    public enum State: String, Codable {
        case apply
        case ok
    }

    public var state: State?
    public var text: String?
    public var stateTime: Int64 = 0
    public var deleted: Bool? = false
    private var _deletedTime: Int64? = 0
    public var blocked: Bool? = false
    private var _blockedTime: Int64? = 0

    public var deletedTime: Int64 {
        return _deletedTime ?? 0
    }

    public var blockedTime: Int64 {
        return _blockedTime ?? 0
    }

    enum CodingKeys: String, CodingKey {
        case state
        case text
        case stateTime
        case deleted
        case _deletedTime = "deletedTime"
        case blocked
        case _blockedTime = "blockedTime"
    }

    public init(
        state: State? = nil,
        text: String? = nil,
        stateTime: Int64? = nil,
        deleted: Bool? = false,
        deletedTime: Int64? = nil,
        blocked: Bool? = false,
        blockedTime: Int64? = nil
    ) {
        self.state = state
        self.text = text
        self.stateTime = stateTime ?? 0
        self.deleted = deleted
        self._deletedTime = deletedTime ?? 0
        self.blocked = blocked
        self._blockedTime = blockedTime ?? 0
    }
}

public final class ContactRelationshipEvent: NostrEvent, NIP44v2EncryptedWithIdentifierEvent {
    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    init(content: String = "", tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .contactRelationship, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    /// get event content
    public func getRelationshipContent(using keypair: KeyPair) throws -> ContactRelationshipContent {
        let decryptedContentStr = try decryptedContent(using: keypair)
        let result = try decryptedContentStr.parse(to: ContactRelationshipContent.self)
        return result
    }
}

extension EventCreate {
    /// Creates a kind 39301 event for a contact request or response.
    /// - Parameters:
    ///   - recipient: pubkey hex string
    public func CreateContactRelationship(recipient: String, content: ContactRelationshipContent, signedBy keypair: KeyPair) throws -> ContactRelationshipEvent {
        guard let contentString = content.toJsonString() else {
            throw EventCreatingError.invalidInput
        }
        let encryptedContent = try encrypt(plaintext: contentString, privateKeyA: keypair.privateKeyHex, publicKeyB: recipient)

        let tags = [Tag(name: .identifier, value: recipient)]
        return try ContactRelationshipEvent(content: encryptedContent, tags: tags, signedBy: keypair)
    }
}
