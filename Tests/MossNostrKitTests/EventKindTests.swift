import XCTest
@testable import MossNostrKit

final class EventKindTests: XCTestCase {
    func testRawValuesRemainStable() {
        XCTAssertEqual(EventKind.metadata.rawValue, 0)
        XCTAssertEqual(EventKind.voiceCallMsg.rawValue, 104)
        XCTAssertEqual(EventKind.giftWrap.rawValue, 1059)
        XCTAssertEqual(EventKind.burnAfterReadMsg.rawValue, 1404)
        XCTAssertEqual(EventKind.groupMetadata.rawValue, 3040)
        XCTAssertEqual(EventKind.groupBARMessage.rawValue, 3048)
        XCTAssertEqual(EventKind.channelMessage.rawValue, 4001)
        XCTAssertEqual(EventKind.burnAfterReadTTL.rawValue, 39306)
        XCTAssertEqual(EventKind.teamMessage.rawValue, 90001)
    }

    func testRemovedKindsAreNotRegistered() {
        let removedKinds = [3, 106, 3043, 3044, 3045, 3046, 3047, 3049, 3050, 20041, 20042, 32040, 32042, 39304, 39305]

        for rawValue in removedKinds {
            XCTAssertNil(EventTypeResolver.resolve(EventKind(rawValue: rawValue)))
        }
    }

    func testUnknownKindPreservesRawValue() throws {
        let kind = EventKind(rawValue: 123_456)

        XCTAssertEqual(kind, .unknown(123_456))

        let encoded = try JSONEncoder().encode(kind)
        XCTAssertEqual(String(decoding: encoded, as: UTF8.self), "123456")

        let decoded = try JSONDecoder().decode(EventKind.self, from: encoded)
        XCTAssertEqual(decoded.rawValue, 123_456)
    }

    func testKnownKindDecodesFromRawInteger() throws {
        let decoded = try JSONDecoder().decode(EventKind.self, from: Data("3042".utf8))

        XCTAssertEqual(decoded, .groupMessage)
    }

    func testRelayResponseDecodesApplicationEventToTypedClass() throws {
        let data = Data(
            #"["EVENT","subscription",{"id":"id","pubkey":"pubkey","created_at":1,"kind":104,"tags":[],"content":"","sig":null}]"#.utf8
        )
        let response = try XCTUnwrap(RelayResponse.decode(data: data))

        guard case .event(let subscriptionId, let event) = response else {
            return XCTFail("Expected an EVENT response")
        }

        XCTAssertEqual(subscriptionId, "subscription")
        XCTAssertTrue(event is VoiceCallMsgEvent)
        XCTAssertTrue(event.convertToSubEvent() === event)
    }

    func testExistingSwitchSyntaxStillWorks() {
        let kind = EventKind.voiceCallMsg

        switch kind {
        case .voiceCallMsg:
            break
        default:
            XCTFail("Expected the voice-call-message kind")
        }
    }
}
