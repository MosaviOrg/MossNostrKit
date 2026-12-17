import XCTest
@testable import MossNostrKit

final class ReceivedEventVerifierTests: XCTestCase {
    private func keyPair(_ last: String) throws -> KeyPair {
        try XCTUnwrap(KeyPair(privateKeyHex: String(repeating: "0", count: 63) + last))
    }

    private func signedEvent(content: String = "hello", by keyPair: KeyPair) throws -> NostrEvent {
        try NostrEvent(kind: .textNote, content: content, signedBy: keyPair)
    }

    private func copy(
        _ event: NostrEvent,
        id: String? = nil,
        pubkey: String? = nil,
        content: String? = nil,
        signature: String?? = nil
    ) -> NostrEvent {
        NostrEvent(
            id: id ?? event.id,
            pubkey: pubkey ?? event.pubkey,
            createdAt: event.createdAt,
            kind: event.kind,
            tags: event.tags,
            content: content ?? event.content,
            signature: signature ?? event.signature
        )
    }

    func testAcceptsCorrectlySignedEvent() throws {
        let event = try signedEvent(by: keyPair("1"))
        XCTAssertTrue(ReceivedEventVerifier(capacity: 8).isValid(event))
    }

    func testRejectsTamperedContent() throws {
        let event = try signedEvent(by: keyPair("1"))
        let tampered = copy(event, content: "changed")
        XCTAssertFalse(ReceivedEventVerifier(capacity: 8).isValid(tampered))
    }

    func testRejectsTamperedId() throws {
        let event = try signedEvent(by: keyPair("1"))
        let tampered = copy(event, id: String(repeating: "a", count: 64))
        XCTAssertFalse(ReceivedEventVerifier(capacity: 8).isValid(tampered))
    }

    func testRejectsTamperedSignature() throws {
        let event = try signedEvent(by: keyPair("1"))
        let signature = try XCTUnwrap(event.signature)
        let flipped = (signature.first == "0" ? "1" : "0") + signature.dropFirst()
        XCTAssertFalse(ReceivedEventVerifier(capacity: 8).isValid(copy(event, signature: .some(flipped))))
    }

    func testRejectsUnsignedEvent() throws {
        let event = try signedEvent(by: keyPair("1"))
        XCTAssertFalse(ReceivedEventVerifier(capacity: 8).isValid(copy(event, signature: .some(nil))))
    }

    func testRejectsEventClaimingAnotherPubkey() throws {
        let author = try keyPair("1")
        let victim = try keyPair("2")
        let original = try signedEvent(by: author)
        // Claim the victim's key and recompute the id; the author's signature no longer matches.
        let forgedWithoutId = copy(original, pubkey: victim.publicKeyHex)
        let forged = copy(forgedWithoutId, id: forgedWithoutId.calculatedId)
        XCTAssertFalse(ReceivedEventVerifier(capacity: 8).isValid(forged))
    }

    func testCachedResultIsNotReusedForChangedContentWithSameId() throws {
        let verifier = ReceivedEventVerifier(capacity: 8)
        let event = try signedEvent(by: keyPair("1"))
        XCTAssertTrue(verifier.isValid(event))
        XCTAssertTrue(verifier.isValid(event))
        XCTAssertFalse(verifier.isValid(copy(event, content: "changed")))
    }

    func testCacheEvictsOldestEntryWhenFull() throws {
        let verifier = ReceivedEventVerifier(capacity: 2)
        let signer = try keyPair("1")
        let events = try (0..<3).map { try signedEvent(content: "event \($0)", by: signer) }
        events.forEach { XCTAssertTrue(verifier.isValid($0)) }
        // Evicted entries are verified again rather than rejected.
        XCTAssertTrue(verifier.isValid(events[0]))
    }

    // Events from other clients are serialized by them, not by us. The ids below were computed
    // independently from the NIP-01 serialization; the event must survive decoding and still verify.

    private func receivedEvent(id: String, tagsJSON: String, contentJSON: String) throws -> NostrEvent {
        let signer = try keyPair("1")
        let signature = try signer.sign(id)
        let frame = """
        ["EVENT","sub",{"id":"\(id)","pubkey":"\(signer.publicKeyHex)","created_at":1700000000,"kind":1,\
        "tags":\(tagsJSON),"content":\(contentJSON),"sig":"\(signature)"}]
        """
        guard case .event(_, let event) = RelayResponse.decode(data: Data(frame.utf8)) else {
            XCTFail("EVENT frame did not decode")
            throw CancellationError()
        }
        return event
    }

    func testAcceptsReceivedEventWithNameOnlyTag() throws {
        let event = try receivedEvent(
            id: "b03d613f3572ef5cc2905fb7d63dffc7cf1a2a924887379e161b1ab6af86b005",
            tagsJSON: #"[["-"]]"#,
            contentJSON: #""protected""#
        )
        XCTAssertTrue(ReceivedEventVerifier(capacity: 8).isValid(event))
    }

    func testAcceptsReceivedEventWithUnicodeAndEscapes() throws {
        let event = try receivedEvent(
            id: "9d6603311ec4cc0949f40419a9572ed92bc3de25eb236eb3846cd3c94cb4fa21",
            tagsJSON: #"[["p","79be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798"]]"#,
            contentJSON: #""こんにちは 🌸 a\/b \"q\" \\ é""#
        )
        XCTAssertTrue(ReceivedEventVerifier(capacity: 8).isValid(event))
    }

    func testAcceptsReceivedEventWithControlCharacters() throws {
        let event = try receivedEvent(
            id: "cea4c761366307f082f30c1eccc0172801c5a1b440d5547b423bcdd64c16aa48",
            tagsJSON: "[]",
            contentJSON: #""line1\nline2\ttab\r\b\f\u0001\u001f""#
        )
        XCTAssertTrue(ReceivedEventVerifier(capacity: 8).isValid(event))
    }

    func testNameOnlyTagEncodesWithoutValue() throws {
        let tags = try JSONDecoder().decode([Tag].self, from: Data(#"[["-"],["t",""],["e","id","wss://r"]]"#.utf8))
        let encoded = try JSONEncoder().encode(tags)
        XCTAssertEqual(String(decoding: encoded, as: UTF8.self), #"[["-"],["t",""],["e","id","wss:\/\/r"]]"#)
        XCTAssertEqual(try JSONEncoder().encode([Tag(name: "t", value: "")]), Data(#"[["t",""]]"#.utf8))
    }
}
