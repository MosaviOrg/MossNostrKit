import XCTest
@testable import MossNostrKit

final class HexDecodingTests: XCTestCase {
    func testDecodesUpperAndLowerCaseDigits() {
        XCTAssertEqual("8F31".hexDecoded, Data([0x8F, 0x31]))
        XCTAssertEqual("8f31".hexDecoded, Data([0x8F, 0x31]))
        XCTAssertEqual("00ff7Aa0".hexDecoded, Data([0x00, 0xFF, 0x7A, 0xA0]))
    }

    func testEmptyStringDecodesToEmptyData() {
        XCTAssertEqual("".hexDecoded, Data())
    }

    func testRejectsOddLength() {
        XCTAssertNil("abc".hexDecoded)
    }

    func testRejectsNonHexCharacters() {
        XCTAssertNil("zz".hexDecoded)
        XCTAssertNil("0g".hexDecoded)
        XCTAssertNil("+F".hexDecoded)
        XCTAssertNil("１２".hexDecoded)
    }

    func testRoundTripsWithHexEncoding() {
        let bytes = Data((0...255).map { UInt8($0) })
        let hex = bytes.map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(hex.hexDecoded, bytes)
    }

    func testDecodedStringUsesHexDecoding() {
        XCTAssertEqual("68656c6c6f".decoded(), "hello")
    }
}
