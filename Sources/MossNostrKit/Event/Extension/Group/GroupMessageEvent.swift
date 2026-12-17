import Foundation

/// A group message event.
public final class GroupMessageEvent: NostrEvent, MessageEventOfGroup, RumorProtocol {
    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }
    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: nil)
    }
    init(content: String, tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .groupMessage, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    public static func from(_ event: NostrEvent) -> GroupMessageEvent {
        GroupMessageEvent(id: event.id, pubkey: event.pubkey, createdAt: event.createdAt, kind: event.kind, tags: event.tags, content: event.content, signature: event.signature)
    }
}

extension EventCreate {
    /// Creates a group message rumor event.
    public func CreateGroupMessageRumor(
        groupId: String,
        content: String,
        genPubkey: String,
        tags: [Tag] = [],
        createdAt: Int64 = Int64(Date().timeIntervalSince1970),
        signedBy keypair: KeyPair
    ) throws -> GroupMessageEvent {
        var t: [Tag] = [
            Tag.id(groupId),
            Tag.pubkey(genPubkey)
        ]
        t += tags

        let event = try GroupMessageEvent(content: content, tags: t, createdAt: createdAt, signedBy: keypair)
        return event.rumor
    }
}
