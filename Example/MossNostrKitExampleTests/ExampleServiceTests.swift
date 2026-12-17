import XCTest
@testable import MossNostrKitExample

final class ExampleServiceTests: XCTestCase {
    private let service = ExampleService()
    private let privateKeyHex = String(repeating: "0", count: 63) + "1"

    func testBuildsConnectionInputFromHexPrivateKey() throws {
        let input = try service.makeConnectionInput(
            relayURL: "  wss://relay.example.com  ",
            privateKey: privateKeyHex
        )

        XCTAssertEqual(input.relayURL.absoluteString, "wss://relay.example.com")
        XCTAssertEqual(input.keyPair.privateKeyHex, privateKeyHex)
    }

    func testBuildsConnectionInputFromNsecPrivateKey() throws {
        let originalInput = try service.makeConnectionInput(
            relayURL: "wss://relay.example.com",
            privateKey: privateKeyHex
        )

        let input = try service.makeConnectionInput(
            relayURL: "wss://relay.example.com",
            privateKey: originalInput.keyPair.nsec
        )

        XCTAssertEqual(input.keyPair.publicKeyHex, originalInput.keyPair.publicKeyHex)
    }

    func testBuildsConnectionInputFromPlainWebSocketURL() throws {
        let input = try service.makeConnectionInput(
            relayURL: "ws://127.0.0.1:8080",
            privateKey: privateKeyHex
        )

        XCTAssertEqual(input.relayURL.absoluteString, "ws://127.0.0.1:8080")
    }

    func testRejectsUnsupportedOrMalformedRelayURL() {
        XCTAssertThrowsError(
            try service.makeConnectionInput(
                relayURL: "https://relay.example.com",
                privateKey: privateKeyHex
            )
        )
        XCTAssertThrowsError(
            try service.makeConnectionInput(
                relayURL: "wss://",
                privateKey: privateKeyHex
            )
        )
    }

    func testRejectsInvalidPrivateKey() {
        XCTAssertThrowsError(
            try service.makeConnectionInput(
                relayURL: "wss://relay.example.com",
                privateKey: "not-a-private-key"
            )
        )
    }

    func testCreatesAndVerifiesKindOneEvent() throws {
        let input = try service.makeConnectionInput(
            relayURL: "wss://relay.example.com",
            privateKey: privateKeyHex
        )

        let event = try service.createTextNote(
            content: "Hello from the Example tests",
            signedBy: input.keyPair
        )

        XCTAssertEqual(event.kind.rawValue, 1)
        XCTAssertEqual(event.content, "Hello from the Example tests")
        XCTAssertEqual(event.id, event.calculatedId)
        XCTAssertEqual(event.id.count, 64)
        XCTAssertEqual(event.signature?.count, 128)
        XCTAssertNoThrow(try service.verifyEvent(event))
    }
}
