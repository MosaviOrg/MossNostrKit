import Foundation

/// A group metadata event.
public final class GroupMetadataEvent: NostrEvent, RumorProtocol {
    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: nil)
    }

    init(content: String, tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .groupMetadata, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    public func parseContent() throws -> GroupMetadataContent {
        return try content.parse(to: GroupMetadataContent.self)
    }

    public static func from(_ event: NostrEvent) -> GroupMetadataEvent {
        GroupMetadataEvent(id: event.id, pubkey: event.pubkey, createdAt: event.createdAt, kind: event.kind, tags: event.tags, content: event.content, signature: event.signature)
    }
}

public struct GroupMetadataContent: Codable {
    public var name: String?
    var _picture: String?
    public var notice: String?
    public var shareable: Bool?
    public var members: [String]?
    public var roles: [[String]]?
    public var rolesSig: String?
    public var adminSig: String
    public var disbanded: Bool?
    public var requiresReview: Bool?

    // Treat an empty picture value as missing so URL decoding remains valid.
    public var picture: URL? {
        get {
            guard let p = _picture, !p.isEmpty else {
                return nil
            }
            return URL(string: p)
        }
        set {
            _picture = newValue?.absoluteString
        }
    }

    enum CodingKeys: String, CodingKey {
        case name
        case _picture = "picture"
        case notice, shareable, members, roles, disbanded
        case rolesSig = "roles_sig"
        case adminSig = "admin_sig"
        case requiresReview = "requires_review"
    }

    public init(
        name: String? = nil,
        picture: URL? = nil,
        notice: String? = nil,
        shareable: Bool? = nil,
        members: [String]? = nil,
        roles: [[String]]? = nil,
        rolesSig: String? = nil,
        adminSig: String,
        disbanded: Bool? = nil,
        requiresReview: Bool? = nil
    ) {
        self.name = name
        self._picture = picture?.absoluteString
        self.notice = notice
        self.shareable = shareable
        self.members = members
        self.roles = roles
        self.rolesSig = rolesSig
        self.adminSig = adminSig
        self.disbanded = disbanded
        self.requiresReview = requiresReview
    }
}

extension EventCreate {
    public func CreateGroupMetadataRumor(
        id: String,
        seed: String,
        ownerPubkey: String,
        adminSig: String,
        metadata: GroupMetadataContent,
        signedBy keypair: KeyPair
    ) throws -> GroupMetadataEvent {
        guard let content = metadata.toJsonString() else {
            throw EventCreatingError.invalidInput
        }

        let tags: [Tag] = [
            Tag.id(id),
            Tag.seed(seed),
            Tag.owner(ownerPubkey),
            Tag.sig(adminSig)
        ]

        let event = try GroupMetadataEvent(content: content, tags: tags, signedBy: keypair)
        return event.rumor
    }
}
