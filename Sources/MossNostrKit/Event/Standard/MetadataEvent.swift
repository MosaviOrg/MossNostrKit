// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Events/MetadataEvent.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

public final class MetadataEvent: NostrEvent, NonParameterizedReplaceableEvent {
    public required init(from decoder: any Decoder) throws {
        try super.init(from: decoder)
    }

    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    override private init(kind: EventKind, content: String, tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: kind, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    public init(content: String, tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .metadata, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    /// A dictionary containing all of the properties in the `content` field of the ``NostrEvent``.
    public var rawUserMetadata: [String: Any] {
        guard let data = content.data(using: .utf8) else {
            return [:]
        }
        let dict = try? JSONSerialization.jsonObject(with: data)
        return dict as? [String: Any] ?? [:]
    }

    /// An object that contains decoded user properties from the `content` field of the ``NostrEvent``.
    public var userMetadata: UserMetadata? {
        guard let data = content.data(using: .utf8) else {
            return nil
        }
        var result = try? JSONDecoder().decode(UserMetadata.self, from: data)
        if result != nil {
            // These values are event fields rather than metadata content fields.
            result?.pubkey = pubkey
            result?.content = content
            result?.createdAt = createdAt
        }
        return result
    }
}
