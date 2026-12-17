// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/RelayResponse.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

private struct RelayEventKindMapper: Decodable {
    let kind: EventKind
}

private struct RelayCountResponse: Decodable {
    let count: Int
}

private enum RelayMessageType: String, Decodable {
    case event = "EVENT"
    case notice = "NOTICE"
    case eose = "EOSE"
    case ok = "OK"
    case count = "COUNT"
    case auth = "AUTH"
}

/// A response received from a Nostr relay.
public enum RelayResponse: Decodable {
    public struct OKMessage {
        public let type: OKMessageType
        public let message: String?

        public init(rawMessage: String) {
            let components = rawMessage.split(separator: ":")
            if let firstComponent = components.first {
                type = OKMessageType(rawValue: String(firstComponent)) ?? .unknown
            } else {
                type = .unknown
            }

            message = rawMessage.isEmpty ? nil : rawMessage
        }
    }

    public enum OKMessageType: String, Codable {
        case unknown
        case duplicate
        case pow
        case blocked
        case rateLimited = "rate-limited"
        case invalid
        case error
    }

    case notice(message: String)
    case eose(subscriptionId: String)
    case event(subscriptionId: String, event: NostrEvent)
    case ok(eventId: String, success: Bool, message: OKMessage)
    case count(subscriptionId: String, count: Int)
    case auth(challenge: String)

    public init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        let responseType = try container.decode(RelayMessageType.self)

        switch responseType {
        case .event:
            let subscriptionId = try container.decode(String.self)
            let kindMapper = try container.decode(RelayEventKindMapper.self)
            let eventType = EventTypeResolver.resolve(kindMapper.kind) ?? NostrEvent.self

            // Recreate the container because an unkeyed container cannot move backwards.
            var eventContainer = try decoder.unkeyedContainer()
            _ = try eventContainer.decode(RelayMessageType.self)
            _ = try eventContainer.decode(String.self)
            let event = try eventContainer.decode(eventType)

            self = .event(subscriptionId: subscriptionId, event: event)
        case .notice:
            self = .notice(message: try container.decode(String.self))
        case .eose:
            self = .eose(subscriptionId: try container.decode(String.self))
        case .ok:
            let eventId = try container.decode(String.self)
            let success = try container.decode(Bool.self)
            let rawMessage = try container.decode(String.self)
            self = .ok(
                eventId: eventId,
                success: success,
                message: OKMessage(rawMessage: rawMessage)
            )
        case .count:
            let subscriptionId = try container.decode(String.self)
            let response = try container.decode(RelayCountResponse.self)
            self = .count(subscriptionId: subscriptionId, count: response.count)
        case .auth:
            self = .auth(challenge: try container.decode(String.self))
        }
    }

    /// Decodes a Relay response, returning `nil` when the wire message is malformed.
    public static func decode(data: Data) -> Self? {
        try? JSONDecoder().decode(Self.self, from: data)
    }
}
