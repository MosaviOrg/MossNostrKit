import Foundation

/// The minimum relay capabilities exposed to a relay pool client.
public protocol RelayProtocol: AnyObject {
    var url: URL { get }
    var state: RelayState { get }

    @discardableResult
    func subscribe(with filters: [Filter], subscriptionId: String) throws -> String
}

/// The public interface shared by relay pool implementations.
public protocol RelayPoolProtocol: AnyObject {
    var relayCount: Int { get }
    var isEmpty: Bool { get }
    var connectableRelayCount: Int { get }
    var connectedRelayCount: Int { get }
    var unavailableRelayCount: Int { get }

    @discardableResult
    func subscribe(with filters: [Filter], subscriptionId: String) -> String
    func closeSubscription(with subscriptionId: String)
    func publishEvent(_ event: NostrEvent)
    func publishEvents(_ events: [NostrEvent])
    func recordPublishedEvent(subscriptionId: String, eventId: String)
    func forEachRelay(_ body: (any RelayProtocol) -> Void)
}

/// Receives state changes and events from a relay pool.
public protocol RelayPoolDelegate: AnyObject {
    func relayStateDidChange(_ relay: any RelayProtocol, state: RelayState)
    func relayPool(_ relayPool: any RelayPoolProtocol, didReceive event: RelayEvent)
    func relayPool(_ relayPool: any RelayPoolProtocol, didSendEvent event: RelaySendEvent)
    func relayPool(_ relayPool: any RelayPoolProtocol, didEose event: RelayEoseEvent)
    func prepareRequest(url: URL) -> URLRequest?
}

public extension RelayPoolDelegate {
    func prepareRequest(url: URL) -> URLRequest? {
        nil
    }
}
