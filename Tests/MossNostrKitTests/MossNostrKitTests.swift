import XCTest
@testable import MossNostrKit

final class MossNostrKitTests: XCTestCase {
    func testNIP19MissingRequiredTLVThrowsInsteadOfCrashing() {
        let malformedIdentifiers = [
            Bech32.encode("nprofile", baseEightData: Data()),
            Bech32.encode("nevent", baseEightData: Data()),
            Bech32.encode("naddr", baseEightData: Data([0, 0]))
        ]

        for identifier in malformedIdentifiers {
            XCTAssertThrowsError(try Nip19.decode(identifier)) { error in
                guard case TLVCodingError.missingExpectedData = error else {
                    return XCTFail("Unexpected error: \(error)")
                }
            }
        }
    }

    func testKeyPairDescriptionDoesNotExposePrivateKey() throws {
        let privateKey = String(repeating: "0", count: 63) + "1"
        let keyPair = try XCTUnwrap(KeyPair(privateKeyHex: privateKey))

        XCTAssertEqual(keyPair.description, "KeyPair(publicKeyHex: \(keyPair.publicKeyHex))")
        XCTAssertFalse(keyPair.description.contains(privateKey))
        XCTAssertFalse(keyPair.description.contains(keyPair.nsec))
    }

    func testDirectMessageDecryptsForSenderAndRecipient() throws {
        let sender = try XCTUnwrap(
            KeyPair(privateKeyHex: String(repeating: "0", count: 63) + "1")
        )
        let recipient = try XCTUnwrap(
            KeyPair(privateKeyHex: String(repeating: "0", count: 63) + "2")
        )
        let plaintext = "Hello from NIP-04"
        let event = try TestEventFactory().CreateDirectMessage(
            withContent: plaintext,
            toRecipient: recipient.publicKeyHex,
            signedBy: sender
        )

        XCTAssertEqual(try event.decryptNIP04Content(using: sender), plaintext)
        XCTAssertEqual(try event.decryptNIP04Content(using: recipient), plaintext)
    }

    func testKnownEventKindsKeepTheirRawValues() {
        XCTAssertEqual(EventKind.metadata.rawValue, 0)
        XCTAssertEqual(EventKind.groupMessage.rawValue, 3042)
        XCTAssertEqual(EventKind.burnAfterReadTTL.rawValue, 39306)
    }

    func testUnknownEventKindRoundTrips() throws {
        let kind = EventKind.unknown(123_456)
        let encoded = try JSONEncoder().encode(kind)
        let decoded = try JSONDecoder().decode(EventKind.self, from: encoded)

        XCTAssertEqual(decoded, kind)
    }

    func testFilterEncodesNostrTagKeys() throws {
        let filter = Filter(
            events: ["event-id"],
            pubkeys: ["public-key"],
            identifier: ["identifier"],
            externalIdentifier: ["external-id"],
            k: ["event-kind"]
        )

        let data = try JSONEncoder().encode(filter)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])

        XCTAssertEqual(object["#e"] as? [String], ["event-id"])
        XCTAssertEqual(object["#p"] as? [String], ["public-key"])
        XCTAssertEqual(object["#d"] as? [String], ["identifier"])
        XCTAssertEqual(object["#i"] as? [String], ["external-id"])
        XCTAssertEqual(object["#k"] as? [String], ["event-kind"])
    }

    func testRelayRequestEncodesStandardWireMessages() throws {
        let filter = Filter(kinds: [1], limit: 20)
        let request = try XCTUnwrap(
            RelayRequest.request(subscriptionId: "subscription", filters: [filter]).encoded
        )
        let count = try XCTUnwrap(
            RelayRequest.count(subscriptionId: "subscription", filters: [filter]).encoded
        )
        let close = try XCTUnwrap(
            RelayRequest.close(subscriptionId: "subscription").encoded
        )
        let events = try XCTUnwrap(RelayRequest.events([]).encoded)
        let requestArray = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(request.utf8)) as? [Any]
        )
        let countArray = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(count.utf8)) as? [Any]
        )
        let requestFilter = try XCTUnwrap(requestArray[2] as? [String: Any])
        let countFilter = try XCTUnwrap(countArray[2] as? [String: Any])

        XCTAssertEqual(requestArray[0] as? String, "REQ")
        XCTAssertEqual(requestArray[1] as? String, "subscription")
        XCTAssertEqual(requestFilter["kinds"] as? [Int], [1])
        XCTAssertEqual(requestFilter["limit"] as? Int, 20)
        XCTAssertEqual(countArray[0] as? String, "COUNT")
        XCTAssertEqual(countArray[1] as? String, "subscription")
        XCTAssertEqual(countFilter["kinds"] as? [Int], [1])
        XCTAssertEqual(countFilter["limit"] as? Int, 20)
        XCTAssertEqual(close, #"["CLOSE","subscription"]"#)
        XCTAssertEqual(events, #"["EVENTS",[]]"#)
    }

    func testRelaySubOptionsDetectsDuplicateEvents() {
        let options = RelaySubOptions()

        XCTAssertFalse(options.checkAndAddEvent(with: "event-id"))
        XCTAssertTrue(options.checkAndAddEvent(with: "event-id"))
    }

    func testRelayResponseDecodesKnownEventSubclasses() throws {
        let expectedTypes: [(EventKind, NostrEvent.Type)] = [
            (.metadata, MetadataEvent.self),
            (.textNote, TextNoteEvent.self),
            (.contactRelationship, ContactRelationshipEvent.self),
            (.chatExtAttr, ChatExtAttrEvent.self),
            (.applicationSpecificData, ApplicationSpecificDataEvent.self),
            (.directMessage, DirectMessageEvent.self),
            (.burnAfterReadMsg, BurnAfterReadMsgEvent.self),
            (.burnAfterReadTTL, BurnAfterReadTTLEvent.self),
            (.deletion, DeletionEvent.self),
            (.channelMessage, ChannelMessageEvent.self),
            (.giftWrap, GiftWrapEvent.self),
            (.seal, SealEvent.self),
            (.groupMetadata, GroupMetadataEvent.self),
            (.groupMessage, GroupMessageEvent.self),
            (.groupBARMessage, GroupBARMessageEvent.self),
            (.groupBARServerMsg, GroupBARServerMsgEvent.self),
            (.auth, AuthEvent.self)
        ]

        for (kind, expectedType) in expectedTypes {
            let response = try XCTUnwrap(
                RelayResponse.decode(data: relayEventResponseData(kind: kind.rawValue))
            )

            guard case .event(_, let event) = response else {
                return XCTFail("Expected an EVENT response for kind \(kind.rawValue)")
            }

            XCTAssertEqual(
                ObjectIdentifier(type(of: event)),
                ObjectIdentifier(expectedType),
                "Unexpected event type for kind \(kind.rawValue)"
            )
        }
    }

    func testRelayResponsePreservesUnknownEventAsBaseType() throws {
        let response = try XCTUnwrap(
            RelayResponse.decode(data: relayEventResponseData(kind: 123_456))
        )

        guard case .event(let subscriptionId, let event) = response else {
            return XCTFail("Expected an EVENT response")
        }

        XCTAssertEqual(subscriptionId, "subscription")
        XCTAssertEqual(event.kind.rawValue, 123_456)
        XCTAssertTrue(type(of: event) == NostrEvent.self)
    }

    func testEventTypeResolverMapsKnownEventKind() throws {
        let eventType = try XCTUnwrap(EventTypeResolver.resolve(.channelMessage))

        XCTAssertEqual(ObjectIdentifier(eventType), ObjectIdentifier(ChannelMessageEvent.self))
    }

    func testRelayResponseDecodesControlMessages() throws {
        let ok = try XCTUnwrap(
            RelayResponse.decode(data: Data(#"["OK","event-id",false,"rate-limited: slow down"]"#.utf8))
        )
        let count = try XCTUnwrap(
            RelayResponse.decode(data: Data(#"["COUNT","subscription",{"count":42}]"#.utf8))
        )
        let auth = try XCTUnwrap(
            RelayResponse.decode(data: Data(#"["AUTH","challenge"]"#.utf8))
        )

        guard case .ok(let eventId, let success, let message) = ok else {
            return XCTFail("Expected an OK response")
        }
        XCTAssertEqual(eventId, "event-id")
        XCTAssertFalse(success)
        XCTAssertEqual(message.type, .rateLimited)

        guard case .count(let subscriptionId, let value) = count else {
            return XCTFail("Expected a COUNT response")
        }
        XCTAssertEqual(subscriptionId, "subscription")
        XCTAssertEqual(value, 42)

        guard case .auth(let challenge) = auth else {
            return XCTFail("Expected an AUTH response")
        }
        XCTAssertEqual(challenge, "challenge")
    }

    private func relayEventResponseData(kind: Int) -> Data {
        Data(
            """
            ["EVENT","subscription",{"id":"id","pubkey":"pubkey","created_at":1,"kind":\(kind),"tags":[],"content":"","sig":null}]
            """.utf8
        )
    }
}

private struct TestEventFactory: EventCreate {}
