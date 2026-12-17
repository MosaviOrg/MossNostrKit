// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Events/MetadataEvent.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

public enum UserGender: String, Codable {
    case none = ""
    case male = "male"
    case female = "female"
}

/// User metadata
/// [NIP-01 Basic Event Kinds](https://github.com/nostr-protocol/nips/blob/b503f8a92b22be3037b8115fe3e644865a4fa155/01.md#basic-event-kinds)
public struct UserMetadata: Codable {
    /// The user's name.
    public var name: String?

    /// The user's description of themself.
    public var about: String?

    /// A URL to retrieve the user's picture.
    public var pictureURL: URL?

    /// The user's website address.
    public var website: URL?

    /// A URL to retrieve the user's banner image.
    public var bannerPictureURL: URL?

    /// The user's Nostr address.
    ///
    /// > Note: [NIP-05 Specification](https://github.com/nostr-protocol/nips/blob/master/05.md#nip-05).
    public var nostrAddress: String?

    /// The user's display name.
    /// > Warning: This property is not part of the Nostr specifications.
    public var displayName: String?

    /// The user's gener
    /// - Warning: This property is not part of the Nostr specifications
    public var gender: UserGender = .none

    /// The user's location
    /// - Warning: This property is not part of the Nostr specifications
    public var location: String?

    /// The user is deleted or not
    /// - Warning: This property is not part of the Nostr specifications
    public var deleted: Bool?

    /// User Pubkey Hex
    public var pubkey: String?

    /// The event content, only for store the content of the user metadata
    /// Stores the current user's raw metadata to preserve fields that are not parsed.
    /// - Warning: This property is not part of the Nostr specifications
    public var content: String?

    /// unix timestamp in seconds
    public var createdAt: Int64?

    enum CodingKeys: String, CodingKey {
        case name, about, website, gender, location, deleted, pubkey, content, createdAt
        case pictureURL = "picture"
        case bannerPictureURL = "banner"
        case nostrAddress = "nip05"
        case displayName = "display_name"
    }

    public init(name: String? = nil,
                about: String? = nil,
                pictureURL: URL? = nil,
                website: URL? = nil,
                bannerPictureURL: URL? = nil,
                nostrAddress: String? = nil,
                displayName: String? = nil,
                deleted: Bool? = nil
                ) {
        self.name = name
        self.about = about
        self.pictureURL = pictureURL
        self.website = website
        self.bannerPictureURL = bannerPictureURL
        self.nostrAddress = nostrAddress
        self.displayName = displayName
        self.deleted = deleted
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        about = try container.decodeIfPresent(String.self, forKey: .about)
        pictureURL = try? container.decodeIfPresent(URL.self, forKey: .pictureURL)
        website = try? container.decodeIfPresent(URL.self, forKey: .website)
        bannerPictureURL = try? container.decodeIfPresent(URL.self, forKey: .bannerPictureURL)
        nostrAddress = try container.decodeIfPresent(String.self, forKey: .nostrAddress)
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)
        let genderString = try container.decodeIfPresent(String.self, forKey: .gender)
        if let genderString {
            gender = UserGender(rawValue: genderString) ?? .none
        }
        location = try container.decodeIfPresent(String.self, forKey: .location)
        deleted = try container.decodeIfPresent(Bool.self, forKey: .deleted)
        pubkey = try container.decodeIfPresent(String.self, forKey: .pubkey)
        content = try? container.decodeIfPresent(String.self, forKey: .content)
        createdAt = try? container.decodeIfPresent(Int64.self, forKey: .createdAt)
    }
}

public extension UserMetadata {
    var userName: String? {
        get {
            if let displayName, displayName.count > 0 {
                return displayName
            } else if let name, name.count > 0 {
                return name
            } else if let pubkey {
                return NostrUtils.shortenPubkey(pubkey)
            }
            return nil
        }
        set {
            name = newValue
            displayName = newValue
        }
    }
}
