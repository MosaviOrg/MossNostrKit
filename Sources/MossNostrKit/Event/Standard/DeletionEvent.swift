// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Events/DeletionEvent.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

/// An event that contains one or more references to other events that the
/// event creator would like to delete.
///
/// > Note: [NIP-09 Specification](https://github.com/nostr-protocol/nips/blob/master/09.md)
public final class DeletionEvent: NostrEvent {

    public required init(from decoder: Decoder) throws {
        try super.init(from: decoder)
    }

    public required init(id: String, pubkey: String, createdAt: Int64, kind: EventKind, tags: [Tag], content: String, signature: String?) {
        super.init(id: id, pubkey: pubkey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    init(content: String, tags: [Tag] = [], createdAt: Int64 = Int64(Date().timeIntervalSince1970), signedBy keypair: KeyPair) throws {
        try super.init(kind: .deletion, content: content, tags: tags, createdAt: createdAt, signedBy: keypair)
    }

    /// The reason the creator of the event gave for deleting the included events.
    public var reason: String {
        content
    }

    /// The event ids that the creator requests deletion for.
    public var deletedEventIds: [String] {
        allValues(forTagName: .event)
    }

    public var recipient: String? {
        firstValueForTagName(TagName.pubkey)
    }
}

extension EventCreate {

    /// Creates a ``DeletionEvent`` (kind 5) and signs it with the provided ``Keypair``.
    /// - Parameters:
    ///   - events: The events the signer would like to request deletion for. Only events that match the `id` will be requested for deletion.
    ///   - replaceableEvents: The replaceable events the signer would like to request deletion for. All events that match the `replaceableEventCoordinates`, regardless of if `id` match, will be requested for deletion.
    ///   - keypair: The Keypair to sign with.
    /// - Returns: The signed ``DeletionEvent``.
    ///
    /// > Important: Events can only be deleted using the same keypair that was used to create them.
    /// See [NIP-09 Specification](https://github.com/nostr-protocol/nips/blob/master/09.md)
    public func CreateDeletion(
        events: [NostrEvent] = [],
        replaceableEvents: [ParameterizedReplaceableEvent] = [],
        reason: String? = nil,
        signedBy keypair: KeyPair
    ) throws -> DeletionEvent {
        guard !events.isEmpty || !replaceableEvents.isEmpty else {
            throw EventCreatingError.invalidInput
        }

        // Verify that the events being deleted were created with the same keypair.
        let creatorValidatedEvents = events.filter { $0.pubkey == keypair.publicKey.hex }
        let creatorValidatedReplaceableEvents = replaceableEvents.filter { $0.pubkey == keypair.publicKey.hex }

        guard !creatorValidatedEvents.isEmpty || !creatorValidatedReplaceableEvents.isEmpty else {
            throw EventCreatingError.invalidInput
        }

        let tags: [Tag] = creatorValidatedEvents.map { .event($0.id) } + creatorValidatedReplaceableEvents.compactMap { $0.replaceableEventCoordinates(relayURL: nil)?.tag }
        return try DeletionEvent(content: reason ?? "", tags: tags, signedBy: keypair)
    }

    public func CreateDeletion(
        ids: [String] = [],
        reason: String? = nil,
        extrTags: [Tag] = [],
        signedBy keypair: KeyPair
    ) throws -> DeletionEvent {
        guard !ids.isEmpty else {
            throw EventCreatingError.invalidInput
        }
        let tags: [Tag] = ids.map { .event($0) }

        return try DeletionEvent(content: reason ?? "", tags: tags + extrTags, signedBy: keypair)
    }
}
