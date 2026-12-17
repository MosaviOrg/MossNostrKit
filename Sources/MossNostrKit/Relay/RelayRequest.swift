// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/RelayRequest.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

private struct AnyEncodable: Encodable {
    private let encodeValue: (Encoder) throws -> Void

    init<T: Encodable>(_ value: T) {
        encodeValue = value.encode
    }

    func encode(to encoder: Encoder) throws {
        try encodeValue(encoder)
    }
}

/// A request sent by a Nostr client to a relay.
public enum RelayRequest {
    case close(subscriptionId: String)
    case event(NostrEvent)
    /// Publishes multiple events using the profile Relay extension.
    case events([NostrEvent])
    case count(subscriptionId: String, filters: [Filter])
    case request(subscriptionId: String, filters: [Filter])
    case auth(NostrEvent)

    /// The JSON array representation of the request.
    public var encoded: String? {
        let payload: [AnyEncodable]

        switch self {
        case .close(let subscriptionId):
            payload = [AnyEncodable("CLOSE"), AnyEncodable(subscriptionId)]
        case .event(let event):
            payload = [AnyEncodable("EVENT"), AnyEncodable(event)]
        case .events(let events):
            payload = [AnyEncodable("EVENTS"), AnyEncodable(events)]
        case .count(let subscriptionId, let filters):
            payload = [AnyEncodable("COUNT"), AnyEncodable(subscriptionId)]
                + filters.map(AnyEncodable.init)
        case .request(let subscriptionId, let filters):
            payload = [AnyEncodable("REQ"), AnyEncodable(subscriptionId)]
                + filters.map(AnyEncodable.init)
        case .auth(let event):
            payload = [AnyEncodable("AUTH"), AnyEncodable(event)]
        }

        guard let data = try? JSONEncoder().encode(payload) else {
            return nil
        }

        return String(decoding: data, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
