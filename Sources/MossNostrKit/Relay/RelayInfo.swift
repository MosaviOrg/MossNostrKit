// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/RelayInfo.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

/// A NIP-11 relay information document.
public struct RelayInfo: Codable {
    public let name: String?
    public let pubkey: String?
    public let description: String?
    public let contact: String?
    public let supportedNips: [Int]?
    public let software: String?
    public let version: String?
    public let icon: String?
    public let limitation: Limitation?
    public let tags: [String]?
    public let postingPolicy: String?
    public let paymentsUrl: String?
    public let fees: Fees?

    private enum CodingKeys: String, CodingKey {
        case name
        case pubkey
        case description
        case contact
        case software
        case version
        case icon
        case limitation
        case tags
        case fees
        case supportedNips = "supported_nips"
        case postingPolicy = "posting_policy"
        case paymentsUrl = "payments_url"
    }

    public struct Fees: Codable {
        public let admission: [Fee]?
        public let subscription: [Fee]?
        public let publication: [Fee]?
    }

    public struct Fee: Codable {
        public let kinds: [Int]?
        public let amount: Int?
        public let unit: String?
        public let period: Int?
    }
}

/// Relay limitations described by NIP-11.
public struct Limitation: Codable {
    public var maxMessageLength: Int?
    public var maxSubscriptions: Int?
    public var maxFilters: Int?
    public var maxLimit: Int?
    public var maxSubidLength: Int?
    public var maxEventTags: Int?
    public var maxContentLength: Int?
    public var minPowDifficulty: Int?
    public var authRequired: Bool?
    public var paymentRequired: Bool?
    public var restrictedWrites: Bool?
    public var createdAtLowerLimit: Int?
    public var createdAtUpperLimit: Int?

    private enum CodingKeys: String, CodingKey {
        case maxMessageLength = "max_message_length"
        case maxSubscriptions = "max_subscriptions"
        case maxFilters = "max_filters"
        case maxLimit = "max_limit"
        case maxSubidLength = "max_subid_length"
        case maxEventTags = "max_event_tags"
        case maxContentLength = "max_content_length"
        case minPowDifficulty = "min_pow_difficulty"
        case authRequired = "auth_required"
        case paymentRequired = "payment_required"
        case restrictedWrites = "restricted_writes"
        case createdAtLowerLimit = "created_at_lower_limit"
        case createdAtUpperLimit = "created_at_upper_limit"
    }
}
