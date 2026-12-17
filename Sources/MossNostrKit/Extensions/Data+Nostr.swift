// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Data+Encoding.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import CommonCrypto
import Foundation

enum DataError: Error {
    case generic
}

extension Data {

    var hexString: String {
        let hexDigits = Array("0123456789abcdef".utf16)
        var hexChars = [UTF16.CodeUnit]()
        hexChars.reserveCapacity(self.count * 2)

        for byte in self {
            let (index1, index2) = Int(byte).quotientAndRemainder(dividingBy: 16)
            hexChars.append(hexDigits[index1])
            hexChars.append(hexDigits[index2])
        }

        return String(utf16CodeUnits: hexChars, count: hexChars.count)
    }

    /// The SHA256 hash of the data.
    var sha256: Data {
        var hash = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        withUnsafeBytes {
            _ = CC_SHA256($0.baseAddress, CC_LONG(count), &hash)
        }
        return Data(hash)
    }

    /// The SHA256 string
    var sha256String: String {
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        withUnsafeBytes { bytes in
            _ = CC_SHA256(bytes.baseAddress, CC_LONG(count), &digest)
        }
        var result = ""
        for byte in digest {
            result += String(format: "%02x", byte)
        }
        return result
    }

    /// Random data of a given size.
    static func randomBytes(count: Int) -> Data {
        var bytes = [Int8](repeating: 0, count: count)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
            fatalError("can't copy secure random data")
        }
        return Data(bytes: bytes, count: count)
    }

    /// Converts base two bytes to base 5
    var base5: Data {
        var outputSize = (count * 8) / 5
        if ((count * 8) % 5) != 0 {
            outputSize += 1
        }
        var outputArray: [UInt8] = []
        for idx in (0..<outputSize) {
            let quotient = (idx * 5) / 8
            let remainder = (idx * 5) % 8
            var element = self[quotient] << remainder
            element >>= 3

            if (remainder > 3) && (idx + 1 < outputSize) {
                element = element | (self[quotient + 1] >> (8 - remainder + 3))
            }

            outputArray.append(element)
        }

        return Data(outputArray)
    }

    func base8FromBase5() throws -> Data {
        let destinationBase = 8
        let startingBase = 5
        let maxValueMask: UInt32 = ((UInt32(1)) << 8) - 1
        var value: UInt32 = 0
        var bits: Int = 0
        var output = Data()

        for idx in (0..<count) {
            value = (value << startingBase) | UInt32(self[idx])
            bits += startingBase
            while bits >= destinationBase {
                bits -= destinationBase
                output.append(UInt8((value >> bits) & maxValueMask))
            }
        }

        if ((value << (destinationBase - bits)) & maxValueMask) != 0 || bits >= startingBase {
            throw DataError.generic
        }

        return output
    }
}
