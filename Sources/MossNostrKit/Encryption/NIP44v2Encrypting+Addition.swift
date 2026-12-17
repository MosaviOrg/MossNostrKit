// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/NIP44v2Encrypting.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import CryptoKit
import CryptoSwift
import Foundation
import secp256k1

extension NIP44v2Encrypting {
    /// Encrypts a byte array directly.
    public func encryptWithBytes(plaintext: Data, privateKeyA: String, publicKeyB: String) throws -> String {
        let conversationKey = try conversationKey(privateKeyA: privateKeyA, publicKeyB: publicKeyB)

        return try encryptWithBytes(plaintext: plaintext, conversationKey: conversationKey)
    }

    /// Decrypts directly into a byte array.
    public func decryptWithBytes(payload: String, privateKeyA: String, publicKeyB: String) throws -> [UInt8] {
        let conversationKey = try conversationKey(privateKeyA: privateKeyA, publicKeyB: publicKeyB)

        return try decryptWithBytes(payload: payload, conversationKey: conversationKey)
    }

    func encryptWithBytes(plaintext: Data, conversationKey: ContiguousBytes, nonce: Data? = nil) throws -> String {
        let nonceData: Data
        if let nonce {
            nonceData = nonce
        } else {
            // Fetches randomness from CSPRNG.
            nonceData = Data.randomBytes(count: 32)
        }

        let messageKeys = try messageKeys(conversationKey: conversationKey, nonce: nonceData)
        let padded = try padWithBytes(plaintext)
        let paddedBytes = toBytes(from: padded)

        let chaChaKey = toBytes(from: messageKeys.chaChaKey)
        let chaChaNonce = toBytes(from: messageKeys.chaChaNonce)

        let ciphertext = try ChaCha20(key: chaChaKey, iv: chaChaNonce).encrypt(paddedBytes)
        let ciphertextData = Data(ciphertext)

        let mac = try hmacAad(key: messageKeys.hmacKey, message: ciphertextData, aad: nonceData)

        let data = Data([2]) + nonceData + ciphertextData + mac
        return data.base64EncodedString()
    }

    func padWithBytes(_ plaintext: Data) throws -> Data {
        let unpaddedLength = plaintext.count

        guard 1...4_194_304 ~= unpaddedLength else {
            throw NIP44v2EncryptingError.plaintextLengthInvalid(unpaddedLength)
        }

        let prefix: Data
        if unpaddedLength <= 65535 {
            // Use the two-byte length prefix for compatibility with the legacy format.
            var prefixData = Data(count: 2)
            prefixData.withUnsafeMutableBytes { (ptr: UnsafeMutableRawBufferPointer) in
                ptr.storeBytes(of: UInt16(unpaddedLength).bigEndian, as: UInt16.self)
            }
            prefix = prefixData
        } else {
            // Use the four-byte length prefix for the extended format.
            var prefixData = Data(count: 4)
            prefixData.withUnsafeMutableBytes { (ptr: UnsafeMutableRawBufferPointer) in
                ptr.storeBytes(of: UInt32(unpaddedLength).bigEndian, as: UInt32.self)
            }
            prefix = prefixData
        }

        let suffix = Data(count: try calculatePaddedLength(unpaddedLength) - unpaddedLength)

        return prefix + plaintext + suffix
    }

    func decryptWithBytes(payload: String, conversationKey: ContiguousBytes) throws -> [UInt8] {
        let decodedPayload = try decodePayload(payload)
        let nonce = decodedPayload.nonce
        let ciphertext = decodedPayload.ciphertext
        let ciphertextBytes = toBytes(from: ciphertext)
        let mac = decodedPayload.mac

        let messageKeys = try messageKeys(conversationKey: conversationKey, nonce: nonce)

        let calculatedMac = try hmacAad(key: messageKeys.hmacKey, message: ciphertext, aad: nonce)

        guard calculatedMac == mac else {
            throw NIP44v2EncryptingError.macInvalid
        }

        let chaChaNonce = toBytes(from: messageKeys.chaChaNonce)
        let chaChaKey = toBytes(from: messageKeys.chaChaKey)

        let paddedPlaintext = try ChaCha20(key: chaChaKey, iv: chaChaNonce).decrypt(ciphertextBytes)
        let paddedPlaintextData = Data(paddedPlaintext.bytes)

        return try unpadBytes(paddedPlaintextData)
    }

    func unpadBytes(_ padded: Data) throws -> [UInt8] {
        guard padded.count >= 2 else {
            throw NIP44v2EncryptingError.paddingInvalid
        }

        // Determine whether the payload uses a two-byte or four-byte length prefix.
        let prefixSize: Int
        let unpaddedLength: Int

        // Check the legacy two-byte format first because it is used by most existing payloads.
        let length2Bytes = (Int(padded[0]) << 8) | Int(padded[1])

        if length2Bytes > 0 && 2 + length2Bytes <= padded.count {
            // Validate the two-byte format.
            do {
                let testPaddedLength = try calculatePaddedLength(length2Bytes)
                if padded.count == 2 + testPaddedLength {
                    // The payload uses the legacy two-byte format.
                    prefixSize = 2
                    unpaddedLength = length2Bytes
                } else {
                    throw NIP44v2EncryptingError.paddingInvalid
                }
            } catch {
                // Fall back to the four-byte format when two-byte validation fails.
                guard padded.count >= 4 else {
                    throw NIP44v2EncryptingError.paddingInvalid
                }
                let length4Bytes = (Int(padded[0]) << 24) | (Int(padded[1]) << 16) | (Int(padded[2]) << 8) | Int(padded[3])
                let testPaddedLength = try calculatePaddedLength(length4Bytes)
                guard padded.count == 4 + testPaddedLength else {
                    throw NIP44v2EncryptingError.paddingInvalid
                }
                prefixSize = 4
                unpaddedLength = length4Bytes
            }
        } else if padded.count >= 4 {
            // Validate the extended four-byte format.
            let length4Bytes = (Int(padded[0]) << 24) | (Int(padded[1]) << 16) | (Int(padded[2]) << 8) | Int(padded[3])
            let testPaddedLength = try calculatePaddedLength(length4Bytes)
            guard padded.count == 4 + testPaddedLength else {
                throw NIP44v2EncryptingError.paddingInvalid
            }
            prefixSize = 4
            unpaddedLength = length4Bytes
        } else {
            throw NIP44v2EncryptingError.paddingInvalid
        }

        guard prefixSize + unpaddedLength <= padded.count else {
            throw NIP44v2EncryptingError.paddingInvalid
        }

        let unpadded = toBytes(from: padded)[prefixSize..<prefixSize + unpaddedLength]
        let paddedLength = try calculatePaddedLength(unpaddedLength)

        guard unpaddedLength > 0,
            unpadded.count == unpaddedLength,
            padded.count == prefixSize + paddedLength

        else {
            throw NIP44v2EncryptingError.paddingInvalid
        }

        return Array(unpadded)
    }
}
