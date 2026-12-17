// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/RelayURLValidating.swift and Sources/NostrSDK/String+Hex.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

extension String {

    /// Validates self is well-formatted as a relay URL and returns it if it is valid.
    /// - Returns: The ``URL`` of the relay if it is well-formatted.
    public func validateRelayURLString() throws -> URL {
        return try Self.validateRelayURLString(self)
    }

    /// Validates that a URL string is well-formatted as a relay URL and returns it if it is valid.
    /// - Parameters:
    ///   - relayURLString: The URL string.
    /// - Returns: The ``URL`` of the relay if it is well-formatted.
    /// - Throws: URLError.Code.badURL,  RelayURLError.invalidScheme
    static func validateRelayURLString(_ relayURLString: String) throws -> URL {
        guard let url = URL(string: relayURLString) else {
            throw URLError(.badURL)
        }

        return try URL.validateRelayURL(url)
    }

    /// The hexadecimal data representation of the `String`.
    ///
    /// For example, given a `String` "8F31", the result would be a `Data` of `0x8F31.` It does not convert each character to its Unicode representation.
    ///
    /// > Note: This function will fail and return nil if any character in the `String` is not in the set 0-9, a-f or A-F.
    var hexDecoded: Data? {
        let digits = Array(utf8)
        guard digits.count.isMultiple(of: 2) else { return nil }

        var data = Data(capacity: digits.count / 2)
        var index = digits.startIndex
        while index < digits.endIndex {
            guard let high = Self.hexValue(of: digits[index]),
                  let low = Self.hexValue(of: digits[index + 1]) else {
                return nil
            }
            data.append(high << 4 | low)
            index += 2
        }
        return data
    }

    /// The value of a single ASCII hexadecimal digit, or `nil` if `digit` is not one.
    private static func hexValue(of digit: UInt8) -> UInt8? {
        switch digit {
        case UInt8(ascii: "0")...UInt8(ascii: "9"):
            return digit - UInt8(ascii: "0")
        case UInt8(ascii: "a")...UInt8(ascii: "f"):
            return digit - UInt8(ascii: "a") + 10
        case UInt8(ascii: "A")...UInt8(ascii: "F"):
            return digit - UInt8(ascii: "A") + 10
        default:
            return nil
        }
    }

    func decoded(using encoding: String.Encoding = .utf8) -> String? {
        guard let hexData = hexDecoded else {
            return nil
        }
        return String(data: hexData, encoding: encoding)
    }

    /// json string to dictionary
    func convertToDictionary() -> [String: Any]? {
        if let data = self.data(using: .utf8) {
            do {
                return try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
            } catch {
                // do nothing
            }
        }
        return nil
    }

    /// json string to any object
    /// - Parameter encoded:
    /// - Returns:
    func parse<T>(to encoded: T.Type) throws -> T where T: Decodable {
        guard let data = self.data(using: .utf8) else {
            throw NSError(domain: "String", code: 0, userInfo: ["parse": "Data is nil"])
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
