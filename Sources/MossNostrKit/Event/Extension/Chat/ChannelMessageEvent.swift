import Foundation

/// A channel message event.
public final class ChannelMessageEvent: NostrEvent, MessageEventOfChannel {
    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }
    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }
    init(content: String, tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .channelMessage, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    public static func from(_ event: NostrEvent) -> ChannelMessageEvent {
        ChannelMessageEvent(id: event.id, pubkey: event.pubkey, createdAt: event.createdAt, kind: event.kind, tags: event.tags, content: event.content, signature: event.signature)
    }
}

extension EventCreate {
    /// Creates a channel message event.
    public func CreateChannelMessage(
        channelId: String,
        content: String,
        tags: [Tag] = [],
        createdAt: Int64 = Int64(Date().timeIntervalSince1970),
        signedBy keypair: KeyPair
    ) throws -> ChannelMessageEvent {
        var t: [Tag] = [
            Tag.pubkey(channelId)
        ]
        t += tags

        let event = try ChannelMessageEvent(content: content, tags: t, createdAt: createdAt, signedBy: keypair)
        return event
    }
}
