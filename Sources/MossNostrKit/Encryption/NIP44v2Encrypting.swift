// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/NIP44v2Encrypting.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import CryptoKit
import CryptoSwift
import Foundation
import secp256k1

public enum NIP44v2EncryptingError: Error {
    case aadLengthInvalid(Int)
    case base64EncodingFailed
    case chaCha20DecryptionFailed
    case chaCha20EncryptionFailed
    case conversationKeyLengthInvalid(Int)
    case dataSizeInvalid(Int)
    case macInvalid
    case nonceLengthInvalid(Int)
    case paddingInvalid
    case payloadSizeInvalid(Int)
    case plaintextLengthInvalid(Int)
    case privateKeyInvalid
    case publicKeyInvalid
    case sharedSecretComputationFailed
    case unknownVersion(Int? = nil)
    case unpaddedLengthInvalid(Int)
    case utf8EncodingFailed
}

struct DecodedPayload {
    let nonce: Data
    let ciphertext: Data
    let mac: Data
}

struct MessageKeys {
    let chaChaKey: Data
    let chaChaNonce: Data
    let hmacKey: Data
}

/// Introduces a data format for keypair-based encryption.
/// See [NIP-44 - Encrypted Payloads](https://github.com/nostr-protocol/nips/blob/master/44.md).
public protocol NIP44v2Encrypting {}

extension NIP44v2Encrypting {

    /// Produces a `String` containing `plaintext` that has been encrypted using the `privateKey` of user A and the `publicKey`  of user B.
    ///
    /// The result is non-deterministic because a cryptographically secure pseudorandom generated nonce is used each time,
    /// but can be decrypted deterministically with a call to ``NIP44v2Encrypting/decrypt(payload:privateKeyA:publicKeyB:)``,
    /// where user A and user B are interchangeable.
    ///
    /// This function can `throw` an error from ``NIP44v2EncryptingError`` if it fails to encrypt the plaintext.
    ///
    /// - Parameters:
    ///   - plaintext: The plaintext to encrypt.
    ///   - privateKeyA: The private key of user A.
    ///   - publicKeyB: The public key of user B.
    /// - Returns: The encrypted ciphertext.
    public func encrypt(plaintext: String, privateKeyA: String, publicKeyB: String) throws -> String {
        let conversationKey = try conversationKey(privateKeyA: privateKeyA, publicKeyB: publicKeyB)

        return try encrypt(plaintext: plaintext, conversationKey: conversationKey)
    }

    /// Produces a `String` containing `payload` that has been decrypted using the `privateKey` of user A and the `publicKey` of user B,
    /// and the result is identical to if the `privateKey` of user B and `publicKey` of user A were used to decrypt `payload` instead.
    ///
    /// Any ciphertext returned from the call to ``NIP44v2Encrypting/encrypt(plaintext:privateKeyA:publicKeyB:)``
    /// can be decrypted, where user A and B are interchangeable.
    ///
    /// This function can `throw` an error from ``NIP44v2EncryptingError`` if it fails to decrypt the payload.
    ///
    /// - Parameters:
    ///   - payload: The payload to decrypt.
    ///   - privateKeyA: The private key of user A.
    ///   - publicKeyB: The public key of user B.
    /// - Returns: The decrypted plaintext message.
    public func decrypt(payload: String, privateKeyA: String, publicKeyB: String) throws -> String {
        let conversationKey = try conversationKey(privateKeyA: privateKeyA, publicKeyB: publicKeyB)

        return try decrypt(payload: payload, conversationKey: conversationKey)
    }
}

extension NIP44v2Encrypting {

    /// Calculates length of the padded byte array.
    func calculatePaddedLength(_ unpaddedLength: Int) throws -> Int {
        guard unpaddedLength > 0 else {
            throw NIP44v2EncryptingError.unpaddedLengthInvalid(unpaddedLength)
        }
        if unpaddedLength <= 32 {
            return 32
        }

        let nextPower = 1 << (Int(floor(log2(Double(unpaddedLength) - 1))) + 1)
        let chunk: Int

        if nextPower <= 256 {
            chunk = 32
        } else {
            chunk = nextPower / 8
        }

        return chunk * (Int(floor((Double(unpaddedLength) - 1) / Double(chunk))) + 1)
    }

    /// Converts unpadded plaintext to padded bytes.
    func pad(_ plaintext: String) throws -> Data {
        guard let unpadded = plaintext.data(using: .utf8) else {
            throw NIP44v2EncryptingError.utf8EncodingFailed
        }

        let unpaddedLength = unpadded.count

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

        return prefix + unpadded + suffix
    }

    /// Converts padded bytes to unpadded plaintext.
    func unpad(_ padded: Data) throws -> String {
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
            padded.count == prefixSize + paddedLength,
            let result = String(data: Data(unpadded), encoding: .utf8)
        else {
            throw NIP44v2EncryptingError.paddingInvalid
        }

        return result
    }

    func decodePayload(_ payload: String) throws -> DecodedPayload {
        let payloadLength = payload.count

        guard payloadLength > 0 && payload.first != "#" else {
            throw NIP44v2EncryptingError.unknownVersion()
        }
        guard 132...7_864_408 ~= payloadLength else {
            throw NIP44v2EncryptingError.payloadSizeInvalid(payloadLength)
        }

        guard let data = Data(base64Encoded: payload) else {
            throw NIP44v2EncryptingError.base64EncodingFailed
        }

        let dataLength = data.count

        guard 99...5_898_304 ~= dataLength else {
            throw NIP44v2EncryptingError.dataSizeInvalid(dataLength)
        }

        guard let version = data.first else {
            throw NIP44v2EncryptingError.unknownVersion()
        }

        guard version == 2 else {
            throw NIP44v2EncryptingError.unknownVersion(Int(version))
        }

        let nonce = data[data.index(data.startIndex, offsetBy: 1)..<data.index(data.startIndex, offsetBy: 33)]
        let ciphertext = data[data.index(data.startIndex, offsetBy: 33)..<data.index(data.startIndex, offsetBy: dataLength - 32)]
        let mac = data[data.index(data.startIndex, offsetBy: dataLength - 32)..<data.index(data.startIndex, offsetBy: dataLength)]

        return DecodedPayload(nonce: nonce, ciphertext: ciphertext, mac: mac)
    }

    func hmacAad(key: Data, message: Data, aad: Data) throws -> Data {
        guard aad.count == 32 else {
            throw NIP44v2EncryptingError.aadLengthInvalid(aad.count)
        }

        let combined = aad + message

        return Data(CryptoKit.HMAC<CryptoKit.SHA256>.authenticationCode(for: combined, using: SymmetricKey(data: key)))
    }

    internal func toBytes(from data: Data) -> [UInt8] {
        data.withUnsafeBytes { bytesPointer in Array(bytesPointer) }
    }

    private func preparePublicKeyBytes(from publicKey: String) throws -> [UInt8] {
        guard let publicKeyHexDecoded = publicKey.hexDecoded else {
            throw NIP44v2EncryptingError.publicKeyInvalid
        }
        let publicKeyBytes = toBytes(from: publicKeyHexDecoded)

        let prefix = Data([2])
        let prefixBytes = toBytes(from: prefix)

        return prefixBytes + publicKeyBytes
    }

    private func parsePublicKey(from bytes: [UInt8]) throws -> secp256k1_pubkey {
        var publicKey = secp256k1_pubkey()
        guard secp256k1_ec_pubkey_parse(secp256k1.Context.rawRepresentation, &publicKey, bytes, bytes.count) == 1 else {
            throw NIP44v2EncryptingError.publicKeyInvalid
        }
        return publicKey
    }

    private func computeSharedSecret(using publicKey: secp256k1_pubkey, and privateKeyBytes: [UInt8]) throws -> [UInt8] {
        var sharedSecret = [UInt8](repeating: 0, count: 32)
        var mutablePublicKey = publicKey

        // Multiplication of point B by scalar a (a ⋅ B), defined in [BIP340](https://github.com/bitcoin/bips/blob/e918b50731397872ad2922a1b08a5a4cd1d6d546/bip-0340.mediawiki).
        // The operation produces a shared point, and we encode the shared point's 32-byte x coordinate, using method bytes(P) from BIP340.
        // Private and public keys must be validated as per BIP340: pubkey must be a valid, on-curve point, and private key must be a scalar in range [1, secp256k1_order - 1]
        guard
            secp256k1_ecdh(
                secp256k1.Context.rawRepresentation,
                &sharedSecret,
                &mutablePublicKey,
                privateKeyBytes,
                { (output, x32, _, _) in
                    memcpy(output, x32, 32)
                    return 1
                },
                nil
            ) != 0
        else {
            throw NIP44v2EncryptingError.sharedSecretComputationFailed
        }
        return sharedSecret
    }

    /// Calculates long-term key between users A and B.
    /// The conversation key of A's private key and B's public key is equal to the conversation key of B's private key and A's public key.
    func conversationKey(privateKeyA: String, publicKeyB: String) throws -> ContiguousBytes {
        guard let privateKeyAHexDecoded = privateKeyA.hexDecoded else {
            throw NIP44v2EncryptingError.privateKeyInvalid
        }
        let privateKeyABytes = toBytes(from: privateKeyAHexDecoded)
        let publicKeyBBytes = try preparePublicKeyBytes(from: publicKeyB)
        let parsedPublicKeyB = try parsePublicKey(from: publicKeyBBytes)
        let sharedSecret = try computeSharedSecret(using: parsedPublicKeyB, and: privateKeyABytes)

        return CryptoKit.HKDF<CryptoKit.SHA256>.extract(inputKeyMaterial: SymmetricKey(data: sharedSecret), salt: Data("nip44-v2".utf8))
    }

    /// Calculates unique per-message key.
    func messageKeys(conversationKey: ContiguousBytes, nonce: Data) throws -> MessageKeys {
        let conversationKeyByteCount = conversationKey.bytes.count
        guard conversationKeyByteCount == 32 else {
            throw NIP44v2EncryptingError.conversationKeyLengthInvalid(conversationKeyByteCount)
        }

        guard nonce.count == 32 else {
            throw NIP44v2EncryptingError.nonceLengthInvalid(nonce.count)
        }

        let keys = CryptoKit.HKDF<CryptoKit.SHA256>.expand(pseudoRandomKey: conversationKey, info: nonce, outputByteCount: 76)
        let keysBytes = keys.bytes

        let chaChaKey = Data(keysBytes[0..<32])
        let chaChaNonce = Data(keysBytes[32..<44])
        let hmacKey = Data(keysBytes[44..<76])

        return MessageKeys(chaChaKey: chaChaKey, chaChaNonce: chaChaNonce, hmacKey: hmacKey)
    }

    func encrypt(plaintext: String, conversationKey: ContiguousBytes, nonce: Data? = nil) throws -> String {
        let nonceData: Data
        if let nonce {
            nonceData = nonce
        } else {
            // Fetches randomness from CSPRNG.
            nonceData = Data.randomBytes(count: 32)
        }

        let messageKeys = try messageKeys(conversationKey: conversationKey, nonce: nonceData)
        let padded = try pad(plaintext)
        let paddedBytes = toBytes(from: padded)

        let chaChaKey = toBytes(from: messageKeys.chaChaKey)
        let chaChaNonce = toBytes(from: messageKeys.chaChaNonce)

        let ciphertext = try ChaCha20(key: chaChaKey, iv: chaChaNonce).encrypt(paddedBytes)
        let ciphertextData = Data(ciphertext)

        let mac = try hmacAad(key: messageKeys.hmacKey, message: ciphertextData, aad: nonceData)

        let data = Data([2]) + nonceData + ciphertextData + mac
        return data.base64EncodedString()
    }

    /// Compares two byte sequences without exiting early on the first mismatch.
    ///
    /// The running time depends only on the lengths of the inputs (which are public for a MAC),
    /// not on their contents.
    func constantTimeEquals(_ lhs: Data, _ rhs: Data) -> Bool {
        guard lhs.count == rhs.count else {
            return false
        }
        var difference: UInt8 = 0
        for (left, right) in zip(lhs, rhs) {
            difference |= left ^ right
        }
        return difference == 0
    }

    func decrypt(payload: String, conversationKey: ContiguousBytes) throws -> String {
        let decodedPayload = try decodePayload(payload)
        let nonce = decodedPayload.nonce
        let ciphertext = decodedPayload.ciphertext
        let ciphertextBytes = toBytes(from: ciphertext)
        let mac = decodedPayload.mac

        let messageKeys = try messageKeys(conversationKey: conversationKey, nonce: nonce)

        let calculatedMac = try hmacAad(key: messageKeys.hmacKey, message: ciphertext, aad: nonce)

        // Compare in constant time so the check does not leak how many leading bytes matched.
        guard constantTimeEquals(calculatedMac, mac) else {
            throw NIP44v2EncryptingError.macInvalid
        }

        let chaChaNonce = toBytes(from: messageKeys.chaChaNonce)
        let chaChaKey = toBytes(from: messageKeys.chaChaKey)

        let paddedPlaintext = try ChaCha20(key: chaChaKey, iv: chaChaNonce).decrypt(ciphertextBytes)
        let paddedPlaintextData = Data(paddedPlaintext.bytes)

        return try unpad(paddedPlaintextData)
    }
}
