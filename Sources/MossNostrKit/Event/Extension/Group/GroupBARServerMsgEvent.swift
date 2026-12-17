import Foundation

public final class GroupBARServerMsgEvent: NostrEvent, MessageEventOfGroup {
    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    public init(content: String, tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .groupBARServerMsg, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }
}
