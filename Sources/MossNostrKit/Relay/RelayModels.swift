// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Relay.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

/// The connection state of a relay.
public enum RelayState: Equatable {
    case notConnected
    case connecting
    case attemptReconnecting
    case connected
    case error(Error)
    case unavailable

    public static func == (lhs: RelayState, rhs: RelayState) -> Bool {
        switch (lhs, rhs) {
        case (.notConnected, .notConnected),
             (.connecting, .connecting),
             (.attemptReconnecting, .attemptReconnecting),
             (.connected, .connected),
             (.unavailable, .unavailable):
            return true
        case (.error(let lhsError), .error(let rhsError)):
            return (lhsError as NSError).isEqual(rhsError as NSError)
        default:
            return false
        }
    }
}

/// An error produced while creating or sending a relay request.
public enum RelayRequestError: Error, CustomStringConvertible {
    case notConnected
    case invalidRequest
    case emptyFilters

    public var description: String {
        switch self {
        case .notConnected:
            return "There is no connection to the relay WebSocket."
        case .invalidRequest:
            return "The request was invalid."
        case .emptyFilters:
            return "The filters are empty."
        }
    }
}

/// An event received from a relay and its subscription identifier.
public struct RelayEvent: CustomStringConvertible {
    public let event: NostrEvent
    public let subscriptionId: String

    public init(event: NostrEvent, subscriptionId: String) {
        self.event = event
        self.subscriptionId = subscriptionId
    }

    public var description: String {
        "subscriptionId: \(subscriptionId) event: \(event)"
    }
}

/// The result of publishing an event to a relay.
public struct RelaySendEvent: CustomStringConvertible {
    public let eventId: String
    public let relayURL: URL
    public let success: Bool
    public let message: String?

    public init(eventId: String, relayURL: URL, success: Bool, message: String?) {
        self.eventId = eventId
        self.relayURL = relayURL
        self.success = success
        self.message = message
    }

    public var description: String {
        "eventId: \(eventId), success: \(success), message: \(String(describing: message)), from relay: \(relayURL.absoluteString)"
    }
}

/// An end-of-stored-events response from a relay.
public struct RelayEoseEvent: CustomStringConvertible {
    public let subscriptionId: String
    public let relayURL: URL
    public var error: Error?

    public init(subscriptionId: String, relayURL: URL, error: Error? = nil) {
        self.subscriptionId = subscriptionId
        self.relayURL = relayURL
        self.error = error
    }

    public var description: String {
        "eose: \(subscriptionId) from relay: \(relayURL.absoluteString)"
    }
}
