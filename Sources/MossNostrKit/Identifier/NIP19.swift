// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/MetadataCoding.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

enum Nip19PrefixType: String {
    case nprofile
    case nevent
    case naddr
    case nrelay
    case note
    case npub
    case nsec
}

/// An error encountered while encoding or decoding TLV (Type-Length-Value) data.
public enum TLVCodingError: Error {
    case unknownPrefix
    case missingExpectedData
    case malformedData
    case failedToEncode
    case inputError
}

/// The components of the TLV-encoded (Type-Length-Value) data.
private enum TLVEncodingType: Int {
    case special, relay, author, kind

    var typeByte: String {
        String(format: "%02x", rawValue)
    }
}

public enum Nip19DecodeResult {
    case nprofile(ProfilePointer)
    case nevent(EventPointer)
    case naddr(AddressPointer)
    case nrelay([String])
    case npub(String)
}

final public class Nip19 {
    // MARK: - Decoding
    public static func decode(_ nip19: String) throws -> (String, Nip19DecodeResult) {
        // Here is an example identifier from NIP-19:
        // "nprofile1qqsrhuxx8l9ex335q7he0f09aej04zpazpl0ne2cgukyawd24mayt8gpp4mhxue69uhhytnc9e3k7mgpz4mhxue69uhkg6nzv9ejuumpv34kytnrdaksjlyr9p"
        let (hrp, checksum) = try Bech32.decode(nip19)
        guard let prefixType = Nip19PrefixType(rawValue: hrp) else {
            throw TLVCodingError.unknownPrefix
        }

        // Given the example profile identifier, the `hrp` will be "nprofile", and we'll use the computed checksum to extract the raw TLV data:
        guard let tlvString = try? checksum.base8FromBase5().hexString else {
            throw TLVCodingError.missingExpectedData
        }

        switch prefixType {
        case .npub:
            return (hrp, Nip19DecodeResult.npub(tlvString))
        default:
            break
        }

        // At this point, the `tlvString` looks like the following:
        // "00203bf0c63fcb93463407af97a5e5ee64fa883d107ef9e558472c4eb9aaaefa459d010d7773733a2f2f722e782e636f6d01157773733a2f2f646a6261732e7361646b622e636f6d"
        // We'll pass that into the next function for TLV decoding.
        let tlv = try Nip19.decodedTLVString(tlvString, prefixType: prefixType)

        return (hrp, tlv)
    }

    // swiftlint:disable:next cyclomatic_complexity
    static func decodedTLVString(_ tlvString: String, prefixType: Nip19PrefixType) throws -> Nip19DecodeResult {
        var pubkey: String?
        var relays: [String] = []
        var eventId: String?
        var identifier: String?
        var kind: Int?

        var scanner = tlvString[...]
        while !scanner.isEmpty {
            let typeByte = scanner.readAndDropFirst(2)
            let lengthByte = scanner.readAndDropFirst(2)
            guard let lengthInBytes = Int(lengthByte, radix: 16) else {
                throw TLVCodingError.malformedData
            }

            let contentBytes = scanner.readAndDropFirst(lengthInBytes * 2)  // 2 chars per byte

            guard let typeInt = Int(typeByte),
                let contentType = TLVEncodingType(rawValue: typeInt)
            else {
                // unrecognized type, NIP-19 says to ignore rather than fail here
                continue
            }

            let content = String(contentBytes)
            switch contentType {
            case .special:
                switch prefixType {
                case .nprofile:
                    pubkey = content
                case .nevent:
                    eventId = content
                case .nrelay:
                    if let decoded = content.decoded(using: .ascii) {
                        relays.append(decoded)
                    }
                case .naddr:
                    if let decoded = content.decoded() {
                        identifier = decoded
                    }
                default:
                    break
                }
            case .relay:
                if let decoded = content.decoded(using: .ascii) {
                    relays.append(decoded)
                }
            case .author:
                pubkey = content
            case .kind:
                if let kindInt = UInt32(content, radix: 16) {
                    kind = Int(kindInt)
                }
            }
        }

        let relaysOrNil = relays.isEmpty ? nil : relays

        switch prefixType {
        case .nprofile:
            guard let pubkey else {
                throw TLVCodingError.missingExpectedData
            }
            return Nip19DecodeResult.nprofile(ProfilePointer(pubkey: pubkey, relays: relaysOrNil))
        case .nevent:
            guard let eventId else {
                throw TLVCodingError.missingExpectedData
            }
            return Nip19DecodeResult.nevent(EventPointer(id: eventId, relays: relaysOrNil, author: pubkey, kind: kind))
        case .naddr:
            guard let identifier, let pubkey, let kind else {
                throw TLVCodingError.missingExpectedData
            }
            return Nip19DecodeResult.naddr(AddressPointer(identifier: identifier, pubkey: pubkey, kind: kind, relays: relaysOrNil))
        case .nrelay:
            return Nip19DecodeResult.nrelay(relays)
        default:
            throw TLVCodingError.unknownPrefix
        }
    }

    // MARK: - Encoding
    static func npubEncode(_ pubkey: String) throws -> String {
        guard let dataRepresentation = pubkey.hexDecoded else {
            throw TLVCodingError.inputError
        }
        let result = Bech32.encode(Nip19PrefixType.npub.rawValue, baseEightData: dataRepresentation)

        return result
    }
    static func nprofileEncode(pubkey: String, relays: [String]? = nil) throws -> String {
        let tlvEncoded = try tlvEncodedString(
            pubkey: pubkey,
            relays: relays,
            prefixType: Nip19PrefixType.nprofile
        )
        guard let encoded = Bech32.encode(Nip19PrefixType.nprofile.rawValue, hex: tlvEncoded) else {
            throw TLVCodingError.failedToEncode
        }
        return encoded
    }

    static func neventEncode(id: String, relays: [String]? = nil, pubkey: String? = nil, kind: Int? = nil) throws -> String {
        let tlvEncoded = try tlvEncodedString(
            pubkey: pubkey,
            eventId: id,
            kind: kind,
            relays: relays,
            prefixType: Nip19PrefixType.nevent
        )
        guard let encoded = Bech32.encode(Nip19PrefixType.nevent.rawValue, hex: tlvEncoded) else {
            throw TLVCodingError.failedToEncode
        }
        return encoded
    }

    static func naddrEncode(identifier: String, pubkey: String, kind: Int, relays: [String]? = nil) throws -> String {
        let tlvEncoded = try tlvEncodedString(
            pubkey: pubkey,
            identifier: identifier,
            kind: kind,
            relays: relays,
            prefixType: Nip19PrefixType.naddr
        )
        guard let encoded = Bech32.encode(Nip19PrefixType.naddr.rawValue, hex: tlvEncoded) else {
            throw TLVCodingError.failedToEncode
        }
        return encoded
    }

    static func nrelayEncode(_ relays: [String]) throws -> String {
        let tlvEncoded = try tlvEncodedString(relays: relays, prefixType: Nip19PrefixType.nrelay)
        guard let encoded = Bech32.encode(Nip19PrefixType.nrelay.rawValue, hex: tlvEncoded) else {
            throw TLVCodingError.failedToEncode
        }
        return encoded
    }

    private static func tlvEncodedString(
        pubkey: String? = nil,
        eventId: String? = nil,
        identifier: String? = nil,
        kind: Int? = nil,
        relays: [String]? = nil,
        prefixType: Nip19PrefixType
    ) throws -> String {
        let kind: Int32? = kind == nil ? nil : Int32(kind!)
        var contents = ""

        let specialTypeValue: Data?
        switch prefixType {
        case .nprofile:
            guard let pubkey else {
                throw TLVCodingError.missingExpectedData
            }
            specialTypeValue = pubkey.hexadecimalData
        case .nevent:
            guard let eventId else {
                throw TLVCodingError.missingExpectedData
            }
            specialTypeValue = eventId.hexadecimalData
        case .nrelay:
            guard let relay = relays?.first else {
                throw TLVCodingError.missingExpectedData
            }
            specialTypeValue = relay.data(using: .ascii)
        case .naddr:
            specialTypeValue = identifier?.data(using: .utf8)
        default:
            throw TLVCodingError.unknownPrefix
        }

        if let lengthByte = (specialTypeValue ?? Data()).byteLengthString {
            contents.append(TLVEncodingType.special.typeByte)
            contents.append(lengthByte)
            contents.append(specialTypeValue?.hexString ?? "")
        }

        // relays
        if prefixType != .nrelay, let relays = relays {
            for relay in relays where !relay.isEmpty {
                let relayData = relay.data(using: .ascii)
                if let lengthByte = (relayData ?? Data()).byteLengthString {
                    contents.append(TLVEncodingType.relay.typeByte)
                    contents.append(lengthByte)
                    contents.append(relayData?.hexString ?? "")
                }
            }
        }

        if prefixType == .naddr || prefixType == .nevent {
            // author
            if let pubkey, let lengthByte = pubkey.hexadecimalData?.byteLengthString {
                contents.append(TLVEncodingType.author.typeByte)
                contents.append(lengthByte)
                contents.append(pubkey)
            }

            // kind
            if let kind {
                var bigEndianData = Data()
                withUnsafeBytes(of: kind.bigEndian) { bigEndianData.append(contentsOf: $0) }
                if let lengthByte = bigEndianData.byteLengthString {
                    contents.append(TLVEncodingType.kind.typeByte)
                    contents.append(lengthByte)
                    contents.append(bigEndianData.hexString)
                }
            }
        }

        return contents
    }
}

extension Substring {

    /// Extracts the leading characters in a String.
    /// - Parameter numberOfCharacters: The number of characters to read.
    /// - Returns: The extracted characters.
    ///
    /// > Note: This function mutates the string by removing the leading characters from it.
    fileprivate mutating func readAndDropFirst(_ numberOfCharacters: Int = 1) -> Substring {
        let result = prefix(numberOfCharacters)
        self = dropFirst(numberOfCharacters)
        return result
    }
}

extension String {
    /// The hexadecimal data representation of the `String`.
    ///
    /// For example, given a `String` "8F31", the result would be a `Data` of `0x8F31.` It does not convert each character to its Unicode representation.
    ///
    /// > Note: This function will fail and return nil if any character in the `String` is not in the set 0-9 or A-F.
    fileprivate var hexadecimalData: Data? {
        var hex = self
        var data = Data()

        while !hex.isEmpty {
            let hexPair = hex.prefix(2)
            hex = String(hex.dropFirst(2))

            if let byte = UInt8(hexPair, radix: 16) {
                data.append(byte)
            } else {
                return nil
            }
        }

        return data
    }
}

extension Data {

    /// The length of the Data in a one-byte hexadecimal string.
    ///
    /// For example, for a Data with 32 bytes, the result will be "20".
    fileprivate var byteLengthString: String? {
        // Ensure the length is representable by a byte (0 to 255)
        guard count >= 0 && count <= 255 else {
            return nil  // Length exceeds one byte
        }

        // Format the length as a two-character hexadecimal string
        return String(format: "%02x", count)
    }
}
