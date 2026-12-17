import XCTest
@testable import MossNostrKit

private struct NIP44Tester: NIP44v2Encrypting {}
private struct NIP04Tester: NIP04Encrypting {}

/// SEC-175: NIP-44 MAC compare, strict NIP-04 payload parsing, log-safe relay message summaries.
final class SEC175Tests: XCTestCase {
    private let privateKeyA = String(repeating: "0", count: 63) + "1"
    private let privateKeyB = String(repeating: "0", count: 63) + "2"

    private func keyPairs() throws -> (KeyPair, KeyPair) {
        (try XCTUnwrap(KeyPair(privateKeyHex: privateKeyA)), try XCTUnwrap(KeyPair(privateKeyHex: privateKeyB)))
    }

    // MARK: NIP-44

    func testConstantTimeEquals() {
        let tester = NIP44Tester()
        XCTAssertTrue(tester.constantTimeEquals(Data(), Data()))
        XCTAssertTrue(tester.constantTimeEquals(Data([1, 2, 3]), Data([1, 2, 3])))
        XCTAssertFalse(tester.constantTimeEquals(Data([1, 2, 3]), Data([1, 2, 4])))
        XCTAssertFalse(tester.constantTimeEquals(Data([0, 2, 3]), Data([1, 2, 3])))
        XCTAssertFalse(tester.constantTimeEquals(Data([1, 2, 3]), Data([1, 2])))
    }

    func testNIP44RoundTripAndTamperedMacIsRejected() throws {
        let (a, b) = try keyPairs()
        let tester = NIP44Tester()
        let payload = try tester.encrypt(plaintext: "hello nip44", privateKeyA: a.privateKeyHex, publicKeyB: b.publicKeyHex)
        XCTAssertEqual(try tester.decrypt(payload: payload, privateKeyA: b.privateKeyHex, publicKeyB: a.publicKeyHex), "hello nip44")

        var bytes = try XCTUnwrap(Data(base64Encoded: payload))
        bytes[bytes.count - 1] ^= 0x01
        XCTAssertThrowsError(
            try tester.decrypt(payload: bytes.base64EncodedString(), privateKeyA: b.privateKeyHex, publicKeyB: a.publicKeyHex)
        ) { error in
            guard case NIP44v2EncryptingError.macInvalid = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
    }

    // MARK: NIP-04

    func testNIP04RoundTrip() throws {
        let (a, b) = try keyPairs()
        let tester = NIP04Tester()
        let payload = try tester.encrypt(content: "hello nip04", privateKey: a.privateKeyHex, publicKey: b.publicKeyHex)
        XCTAssertTrue(payload.contains("?iv="))
        XCTAssertEqual(try tester.decrypt(encryptedContent: payload, privateKey: b.privateKeyHex, publicKey: a.publicKeyHex), "hello nip04")
    }

    func testNIP04RejectsMalformedPayloads() throws {
        let (a, b) = try keyPairs()
        let tester = NIP04Tester()
        let payload = try tester.encrypt(content: "hello nip04", privateKey: a.privateKeyHex, publicKey: b.publicKeyHex)
        let parts = payload.components(separatedBy: "?iv=")
        XCTAssertEqual(parts.count, 2)
        let ciphertext = parts[0]
        let iv = parts[1]

        let malformed = [
            "\(ciphertext)?xx=\(iv)",          // wrong marker, same length as "iv="
            "\(ciphertext)?IV=\(iv)",          // marker is case-sensitive
            "\(ciphertext)?\(iv)",             // marker missing
            "\(ciphertext)?iv=",               // empty IV
            "?iv=\(iv)",                       // empty ciphertext
            "\(ciphertext)?iv=\(iv)?iv=\(iv)", // extra section
            "\(ciphertext)?iv=AAAA",           // IV is not 16 bytes
            "\(ciphertext)?iv=!!notbase64!!",
            ciphertext
        ]
        for candidate in malformed {
            XCTAssertThrowsError(try tester.parseNIP04Payload(candidate), candidate)
            XCTAssertThrowsError(
                try tester.decrypt(encryptedContent: candidate, privateKey: b.privateKeyHex, publicKey: a.publicKeyHex),
                candidate
            )
        }

        let parsed = try tester.parseNIP04Payload(payload)
        XCTAssertEqual(parsed.iv.count, 16)
        XCTAssertFalse(parsed.ciphertext.isEmpty)
    }

    // MARK: Relay message log summaries

    func testRequestSummaryOmitsFilterContents() throws {
        let pubkey = String(repeating: "ab", count: 32)
        let filter = Filter(authors: [pubkey], kinds: [1], limit: 10)
        let request = try XCTUnwrap(RelayRequest.request(subscriptionId: "sub-1", filters: [filter, filter]).encoded)
        XCTAssertTrue(request.contains(pubkey))

        let summary = RequestMsg(text: request).logSummary
        XCTAssertTrue(summary.hasPrefix("REQ sub=sub-1 filters=2 bytes="), summary)
        XCTAssertFalse(summary.contains(pubkey))
    }

    func testEventSummaryOmitsContentAndKeepsIdAndKind() throws {
        let event: [String: Any] = [
            "id": "event-id", "pubkey": "author-pubkey", "kind": 4,
            "content": "secret content", "tags": [["p", "recipient-pubkey"]], "sig": "signature"
        ]
        for message in [["EVENT", event], ["EVENT", "sub-2", event]] as [[Any]] {
            let data = try JSONSerialization.data(withJSONObject: message)
            let summary = RelayMessageLogSummary.summarize(String(decoding: data, as: UTF8.self))
            XCTAssertTrue(summary.contains("id=event-id"), summary)
            XCTAssertTrue(summary.contains("kind=4"), summary)
            for secret in ["secret content", "author-pubkey", "recipient-pubkey", "signature"] {
                XCTAssertFalse(summary.contains(secret), summary)
            }
        }
    }

    func testOtherSummaries() {
        XCTAssertEqual(RelayMessageLogSummary.summarize(#"["CLOSE","s"]"#), "CLOSE sub=s bytes=13")
        XCTAssertEqual(RelayMessageLogSummary.summarize(#"["OK","e",true,"msg"]"#), "OK id=e accepted=true bytes=21")
        XCTAssertEqual(RelayMessageLogSummary.summarize(#"["NOTICE","private"]"#), "NOTICE bytes=20")
        XCTAssertEqual(RelayMessageLogSummary.summarize("not json"), "unparsed bytes=8")
    }
}
