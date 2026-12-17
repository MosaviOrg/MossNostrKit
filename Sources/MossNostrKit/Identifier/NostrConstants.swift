import Foundation

/// A collection of constants used in Nostr.
public enum Nostr {
    public static let nostrPrefix = "nostr:"
    // https://github.com/nostr-protocol/nips/blob/master/19.md
    public static let privateKeyPrefix = "nsec"
    public static let publicKeyPrefix = "npub"
    public static let notePrefix = "note"

    /// See https://github.com/nostr-protocol/nips/blob/master/19.md
    public static let profilePrefix = "nprofile"
    public static let eventPrefix = "nevent"
}

public typealias SubscriptionId = String

// The d tag used by kind 30078 events that store contact lists.
public let CONTACT_LIST_IDENTIFIER_NAME = "mos-c"

public struct ProfilePointer: Codable {
    let pubkey: String
    let relays: [String]?

    enum CodingKeys: String, CodingKey {
        case pubkey
        case relays
    }
}

public struct EventPointer: Codable {
    let id: String
    let relays: [String]?
    let author: String?
    let kind: Int?

    enum CodingKeys: String, CodingKey {
        case id
        case relays
        case author
        case kind
    }
}

public struct AddressPointer: Codable {
    let identifier: String
    let pubkey: String
    let kind: Int
    let relays: [String]?

    enum CodingKeys: String, CodingKey {
        case identifier
        case pubkey
        case kind
        case relays
    }
}

/// Bech32 regex.
/// @see https://github.com/bitcoin/bips/blob/master/bip-0173.mediawiki#bech32
public let BECH32_REGEX = "[\\x21-\\x7E]{1,83}1[023456789acdefghjklmnpqrstuvwxyz]{6,}"
