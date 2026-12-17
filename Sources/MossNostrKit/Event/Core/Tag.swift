// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Tag.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

/// A constant that describes the type of a ``Tag``.
public enum TagName: String {

    /// a custom emoji that defines the shortcode name and image URL of the image file
    case emoji

    /// points to the id of an event this event is quoting, replying to or referring to somehow
    case event = "e"

    /// coordinates to a replaceable event, which includes the kind number, pubkey that signed the event, and optionally the identifier (if the replaceable event is parameterized)
    case eventCoordinates = "a"

    /// a hashtag to categorize events for easy searching
    case hashtag = "t"

    /// points to a pubkey of someone that is referred to in the event
    case pubkey = "p"

    case publishedAt = "published_at"

    case identifier = "d"

    case externalIdentifier = "i"

    case image

    /// a stringified kind number
    case kind = "k"

    /// labels other entities
    case label = "l"

    /// namespace for a label
    case labelNamespace = "L"

    /// a short subject for a text note, similar to subjects in emails
    case subject

    case summary

    /// a title for an event
    case title

    /// a web URL the event is referring to in some way. See [NIP-24 - Extra metadata fields and tags](https://github.com/nostr-protocol/nips/blob/master/24.md#tags).
    case webURL = "r"

    /// a keyword to mute
    case word

    /// Custom tag that stores the message type.
    case messageType = "msg_type"

    /// Custom tag that marks a message attached to a contact request.
    case greetings = "greetings"

    /// Custom tag containing extended event information.
    case extra = "extra"

    /// Custom group identifier tag.
    case id
    /// Group seed tag.
    case seed
    case owner
    case sig
    case nonce

    /// UNIX timestamp in seconds
    case expiration

    /// Custom burn-after-reading TTL tag.
    case ttl
    /// Legacy tag that distinguishes burn-after-reading setting notices from regular messages.
    case disappearing

    /// Custom minimum client version tag.
    case version
    /// Custom fallback text tag for unsupported message events.
    case fallback
    /// Custom author tag used by server-originated messages instead of `event.pubkey`.
    case replace

    /// Custom chat type tag that distinguishes direct and group conversations.
    case chatType = "chat_type"
}

/// A reference to an event, pubkey, or other content.
///
/// See [NIP-01](https://github.com/nostr-protocol/nips/blob/master/01.md) for an initial definition of tags.
/// See [NIP-10](https://github.com/nostr-protocol/nips/blob/master/10.md) for further refinement and additions to tags.
/// See https://github.com/nostr-protocol/nips/tree/b4cdc1a73d415c79c35655fa02f5e55cd1f2a60c#standardized-tags for a list of all standardized tags.
public class Tag: Codable, Equatable {
    public static func == (lhs: Tag, rhs: Tag) -> Bool {
        lhs.isEqual(to: rhs)
    }

    /// The name of the tag.
    public let name: String

    /// The main value associated with the tag. For example, for the
    /// pubkey name, the `value` is the 32-byte, hex-encoded pubkey.
    public let value: String

    /// The remaining parameters in the array of strings the tag consists of.
    public let otherParameters: [String]

    /// Whether the tag carried a value when it was decoded.
    ///
    /// A tag that has only a name, such as `["-"]`, must be encoded the same way again: the
    /// event id is a hash of the serialized tags, so turning it into `["-", ""]` would change it.
    private let hasValue: Bool

    /// Creates and returns a ``Tag`` object that references some piece of content.
    /// - Parameters:
    ///   - name: The name of the tag.
    ///   - value: The content identifier associated with the type. For example, for the
    ///                        pubkey type, the `value` is the 32-byte, hex-encoded pubkey.
    ///   - otherParameters: The remaining parameters in the array of strings the tag consists of.
    public init(name: String, value: String, otherParameters: [String] = []) {
        self.name = name
        self.value = value
        self.otherParameters = otherParameters
        self.hasValue = true
    }

    /// Creates and returns a ``Tag`` object that references some piece of content.
    /// - Parameters:
    ///   - name: The name of the tag: event, pubkey, kind etc.
    ///   - value: The content identifier associated with the type. For example, for the
    ///                        pubkey type, the `value` is the 32-byte, hex-encoded pubkey.
    ///   - otherParameters: The remaining parameters in the array of strings the tag consists of.
    public convenience init(name: TagName, value: String, otherParameters: [String] = []) {
        self.init(name: name.rawValue, value: value, otherParameters: otherParameters)
    }

    required public init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()

        name = try container.decode(String.self)
        if container.isAtEnd {
            value = ""
            hasValue = false
        } else if let _value = try? container.decode(String.self) {
            value = _value
            hasValue = true
        } else {
            value = ""
            hasValue = true
        }

        var otherParameters = [String]()
        while !container.isAtEnd {
            let value = try container.decode(String.self)
            otherParameters.append(value)
        }
        self.otherParameters = otherParameters
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.unkeyedContainer()
        try container.encode(name)
        if hasValue || !value.isEmpty || !otherParameters.isEmpty {
            try container.encode(value)
        }
        for value in otherParameters {
            try container.encode(value)
        }
    }

    func isEqual(to tag: Tag) -> Bool {
        name == tag.name &&
        value == tag.value &&
        otherParameters == tag.otherParameters
    }

    /// The raw format of a tag, which can be serialized and transmitted.
    ///
    /// For example:
    /// An "e" tag (event tag), has a 32-byte event id as the first value and can optionally have a relay URL after that. So its raw value would look like:
    /// [ "e", "a1d7c5bace61d2faa6005ce903d63bd1387c8073ab6946cd9befbfaa9c828e26", "wss://relay.example.com" ]
    var raw: [String] {
        [name, value] + otherParameters
    }
}

/// Shortcuts for creating common tags
public extension Tag {

    /// An event ``Tag`` with the provided id and other parameters.
    /// - Parameters:
    ///   - eventId: The event id.
    ///   - otherParameters: The other parameters.
    /// - Returns: The event ``Tag``.
    static func event(_ eventId: String, otherParameters: [String] = []) -> Tag {
        Tag(name: .event, value: eventId, otherParameters: otherParameters)
    }

    /// A hashtag ``Tag`` with the provided value.
    /// - Parameter hashtag: The hashtag.
    /// - Returns: The hashtag ``Tag``.
    static func hashtag(_ hashtag: String) -> Tag {
        Tag(name: .hashtag, value: hashtag)
    }

    /// A kind ``Tag`` with the provided value.
    /// - Parameter kind: The kind (``EventKind``).
    /// - Returns: The kind ``Tag``.
    static func kind(_ kind: EventKind) -> Tag {
        Tag(name: .kind, value: String(kind.rawValue))
    }

    /// A pubkey ``Tag`` with the provided pubkey.
    /// - Parameters:
    ///   - pubkey: The pubkey.
    ///   - otherParameters: The other parameters.
    /// - Returns: The pubkey ``Tag``.
    static func pubkey(_ pubkey: String, otherParameters: [String] = []) -> Tag {
        Tag(name: .pubkey, value: pubkey, otherParameters: otherParameters)
    }

    static func link(_ url: URL) -> Tag {
        Tag(name: .webURL, value: url.absoluteString)
    }

    static func messageType(_ type: Int) -> Tag {
        Tag(name: .messageType, value: String(type))
    }

    static func greetings() -> Tag {
        Tag(name: .greetings, value: "")
    }

    static func extra(_ extra: String) -> Tag {
        Tag(name: .extra, value: extra)
    }

    static func id(_ id: String) -> Tag {
        Tag(name: .id, value: id)
    }

    static func seed(_ seed: String) -> Tag {
        Tag(name: .seed, value: seed)
    }

    static func owner(_ owner: String) -> Tag {
        Tag(name: .owner, value: owner)
    }

    static func sig(_ sig: String) -> Tag {
        Tag(name: .sig, value: sig)
    }
}

extension Tag: CustomDebugStringConvertible {
    public var debugDescription: String {
        "Tag(name: \"\(name)\", value: \"\(value)\")"
    }
}

public enum TagMarker: String {
    case root
    case reply
    case quote
}
