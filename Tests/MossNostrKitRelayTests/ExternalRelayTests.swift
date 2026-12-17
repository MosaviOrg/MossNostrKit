import XCTest
@testable import MossNostrKitRelay
import Combine
import Foundation

private final class MockRelayTransport: ExternalRelayTransport {
    let url = URL(string: "wss://relay.example.com")!
    let stateSubject = CurrentValueSubject<RelayWebSocketState, Never>(.notConnected)
    let messageSubject = PassthroughSubject<URLSessionWebSocketTask.Message, Never>()
    private(set) var sentMessages: [URLSessionWebSocketTask.Message] = []

    var state: RelayWebSocketState {
        stateSubject.value
    }

    var statePublisher: AnyPublisher<RelayWebSocketState, Never> {
        stateSubject.eraseToAnyPublisher()
    }

    var messagePublisher: AnyPublisher<URLSessionWebSocketTask.Message, Never> {
        messageSubject.eraseToAnyPublisher()
    }

    func send(_ message: URLSessionWebSocketTask.Message) {
        sentMessages.append(message)
    }
}

final class ExternalRelayTests: XCTestCase {
    func testRelayPoolIgnoresEmptyEventBatch() throws {
        let relay = try Relay(url: URL(string: "wss://relay.example.com")!)
        relay.state = .unavailable
        let pool = RelayPool(relays: [relay])

        pool.publishEvents([])
    }

    func testExternalRelayFollowsTransportStateWithoutOwningLifecycle() throws {
        let transport = MockRelayTransport()
        let relay = try ExternalRelay(transport: transport)

        XCTAssertEqual(relay.state, .notConnected)

        transport.stateSubject.send(.connecting)
        XCTAssertEqual(relay.state, .connecting)

        transport.stateSubject.send(.connected)
        XCTAssertEqual(relay.state, .connected)
    }
}
