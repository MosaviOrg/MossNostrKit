import Combine
import Foundation

/// The connection state reported by an externally managed WebSocket transport.
public enum RelayWebSocketState: Equatable {
    case notConnected
    case connecting
    case connected
    case error(Error)
    case unavailable

    public static func == (lhs: RelayWebSocketState, rhs: RelayWebSocketState) -> Bool {
        switch (lhs, rhs) {
        case (.notConnected, .notConnected),
             (.connecting, .connecting),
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

/// A transport boundary for relays whose WebSocket lifecycle is managed externally.
///
/// Connection creation, reconnection, disconnection, URL changes, and retry policy
/// remain the responsibility of the application layer.
public protocol ExternalRelayTransport: AnyObject {
    var url: URL { get }
    var state: RelayWebSocketState { get }
    var statePublisher: AnyPublisher<RelayWebSocketState, Never> { get }
    var messagePublisher: AnyPublisher<URLSessionWebSocketTask.Message, Never> { get }

    func send(_ message: URLSessionWebSocketTask.Message)
}

/// A compatibility name for an externally managed relay transport.
public typealias RelayWebSocketTransport = ExternalRelayTransport
