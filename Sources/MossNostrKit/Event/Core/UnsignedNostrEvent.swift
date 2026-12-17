// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Events/NostrEvent.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

/// Unsigned Nostr event
public class UnsignedNostrEvent: Codable {
    public var id: String?

    public var pubkey: String?

    /// unix timestamp in seconds
    public var createdAt: Int64?

    /// integer
    public let kind: EventKind

    /// list of tags, see ``Tag``
    public let tags: [Tag]

    /// arbitrary string
    public let content: String

    /// signature, can changed
    public var signature: String?

    private enum CodingKeys: String, CodingKey {
        case id
        case pubkey
        case createdAt = "created_at"
        case kind
        case tags
        case content
        case signature = "sig"
    }

    public init(content: String, kind: EventKind, tags: [Tag], createdAt: Int64? = nil) {
        self.createdAt = createdAt
        self.kind = kind
        self.tags = tags
        self.content = content
    }

    func sign(using keypair: KeyPair) throws -> NostrEvent {
        let signedEvent = try NostrEvent(
            kind: kind,
            content: content,
            tags: tags,
            createdAt: createdAt ?? Int64(Date().timeIntervalSince1970),
            signedBy: keypair
        )
        return signedEvent
    }

    /// The first String value for the provided ``TagName``, if it exists.
    public func firstValueForTagName(_ tag: TagName) -> String? {
        firstValueForRawTagName(tag.rawValue)
    }

    /// The first String value for the provided raw tag name, if it exists.
    public func firstValueForRawTagName(_ tagName: String) -> String? {
        tags.first(where: { $0.name == tagName })?.value
    }

    public func hashId(pubkey: String) {
        if self.id == nil {
            self.pubkey = pubkey
            let id = EventSerializer.identifierForEvent(
                withPubkey: pubkey,
                createdAt: createdAt ?? Int64(Date().timeIntervalSince1970),
                kind: kind.rawValue,
                tags: tags,
                content: content
            )
            self.id = id
        }
    }
}
