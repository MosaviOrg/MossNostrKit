import Foundation

public enum CommonRelayPoolError: LocalizedError {
    case emptyRelay
    case reject(message: String)
    case timeout
    case relayConnect
    case eventSend
    case emptyEvent
    case missingGatewayEnvironment

    public var errorDescription: String? {
        switch self {
        case .emptyRelay:
            return "Relay pool is empty"
        case .reject(let message):
            return "Event rejected: \(message)"
        case .timeout:
            return "Publish event timeout"
        case .relayConnect:
            return "Relay connection failed"
        case .eventSend:
            return "Event build failed"
        case .emptyEvent:
            return "Events array is empty"
        case .missingGatewayEnvironment:
            return "Missing Gateway environment"
        }
    }
}
