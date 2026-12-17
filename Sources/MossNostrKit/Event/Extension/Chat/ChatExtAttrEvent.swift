import Foundation

protocol MetadataExtAttrProtocol {
    var alias: String? { get set }
    var remark: String? { get set }
    var tags: [String]? { get set }
}
public protocol ChatCommonExtAttrProtocol {
    var isMute: Bool? { get set }
    var isSticky: Bool? { get set }
    var isHide: Bool? { get set }
    var deletedMsgAt: Int64? { get set }
    var lastReadedAt: Int64? { get set }
    var chatting: Bool? { get set }
    var type: Int? { get set }
}
protocol GroupMetadataExtAttrProtocol {
    var remark: String? { get set }
    /// Indicates whether a group conversation is saved to contacts.
    var saveToContacts: Bool? { get set }
    /// Indicates whether usernames are displayed in a group conversation.
    var onScreenNames: Bool? { get set }
}

/// Additional contact information.
public struct ChatExtAttr: ChatCommonExtAttrProtocol, MetadataExtAttrProtocol, GroupMetadataExtAttrProtocol, Codable {
    public var alias: String?
    public var remark: String?
    public var tags: [String]?

    public var isMute: Bool? = false
    public var isSticky: Bool? = false
    public var isHide: Bool? = false
    public var deletedMsgAt: Int64? = 0
    public var lastReadedAt: Int64? = 0
    /// ChatType DM: 1, Group: 2
    public var type: Int? = 1

    public var chatting: Bool? = true

    public var saveToContacts: Bool?
    public var onScreenNames: Bool?

    enum CodingKeys: String, CodingKey {
        case alias
        case remark
        case tags
        case isMute
        case isSticky
        case isHide
        case deletedMsgAt
        case lastReadedAt
        case chatting
        case type
        case saveToContacts
        case onScreenNames
    }

    public init(
        alias: String? = nil,
        remark: String? = nil,
        tags: [String]? = nil,
        isMute: Bool? = nil,
        isSticky: Bool? = nil,
        isHide: Bool? = nil,
        deletedMsgAt: Int64? = nil,
        lastReadedAt: Int64? = nil,
        chatting: Bool? = nil,
        type: Int,
        saveToContacts: Bool? = nil,
        onScreenNames: Bool? = nil
    ) {
        self.alias = alias
        self.remark = remark
        self.tags = tags
        self.isMute = isMute ?? false
        self.isSticky = isSticky ?? false
        self.isHide = isHide ?? false
        self.deletedMsgAt = deletedMsgAt ?? 0
        self.lastReadedAt = lastReadedAt ?? 0
        self.chatting = chatting ?? true
        self.type = type
        self.saveToContacts = saveToContacts
        self.onScreenNames = onScreenNames
    }
}

/// Extended contact attributes.

public class ChatExtAttrEvent: NostrEvent, ParameterizedReplaceableEvent, NIP44v2Encrypting {

    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    init(content: String = "", tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .chatExtAttr, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    /// Decrypts the event content.
    /// - Parameter keypair: KeyPair
    func decryptedContent(using keypair: KeyPair) throws -> String {
        let myPubkey = keypair.publicKeyHex

        // Decrypt with the user's private and public keys.
        let decryptedContentStr = try decrypt(payload: content, privateKeyA: keypair.privateKeyHex, publicKeyB: myPubkey)
        return decryptedContentStr
    }

    /// Returns the contact attributes stored in the content.
    public func getExtAttr(using keypair: KeyPair) throws -> ChatExtAttr {
        let decryptedContentStr = try decryptedContent(using: keypair)
        let result = try decryptedContentStr.parse(to: ChatExtAttr.self)
        return result
    }
}

extension EventCreate {
    /// Creates a kind 39302 event for extended contact attributes.
    /// - Parameters:
    ///   - recipient: pubkey hex string
    ///   - extAttr: Contact attributes whose `info` value may be replaced by `info`.
    ///   - info: Additional information encrypted with NIP-44 and stored in `extAttr.info`.
    public func CreateChatExtAttrEvent(
        recipient: String,
        extAttr newExtAttr: ChatExtAttr? = nil,
        createdAt: Int64 = Int64(Date().timeIntervalSince1970),
        signedBy keypair: KeyPair
    ) throws -> ChatExtAttrEvent {
        guard let plaintext = newExtAttr.toJsonString() else {
            throw EventCreatingError.invalidInput
        }

        // Encrypt with the user's private and public keys.
        let encryptedContent = try encrypt(plaintext: plaintext, privateKeyA: keypair.privateKeyHex, publicKeyB: keypair.publicKeyHex)

        let tags = [Tag(name: .identifier, value: recipient)]

        return try ChatExtAttrEvent(content: encryptedContent, tags: tags, createdAt: createdAt, signedBy: keypair)
    }
}
