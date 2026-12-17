import Foundation

/// An event to defines a way for clients to authenticate to relays by signing an ephemeral event.
///
/// > Note: [NIP-42 Specification](https://github.com/nostr-protocol/nips/blob/master/42.md)
public final class AuthEvent: NostrEvent {

    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    init(content: String, tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .auth, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }
}
