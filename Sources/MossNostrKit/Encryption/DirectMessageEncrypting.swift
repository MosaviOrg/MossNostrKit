// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/LegacyDirectMessageEncrypting.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import CommonCrypto
import CryptoKit
import Foundation
import secp256k1

public enum NIP04EncryptingError: Error {
    case privateKeyInvalid
    case pubkeyInvalid
    case unsuccessfulExponentiation
    case encryptionError
    case decryptionError
    case missingValue
}

public protocol NIP04Encrypting {}
extension NIP04Encrypting {

    /// Produces a `String` containing `content` that has been encrypted using a sender's `privateKey` and a recipient's `publicKey`.
    /// This function can `throw` in the case of a failure to create a shared secret, a failure to successfully encrypt, or an invalid `publicKey`.
    ///
    /// - Parameters:
    ///   - content: The content to encrypt.
    ///   - privateKey: The private key of the sender.
    ///   - publicKey: The public key of the intended recipient.
    /// - Returns: Encrypted content.
    public func encrypt(content: String, privateKey: String, publicKey: String) throws -> String {

        let sharedSecret = try getSharedSecret(privateKey: privateKey, recipient: publicKey)

        let ivData = Data.randomBytes(count: 16)
        let iv = [UInt8](ivData)
        let utf8Content = [UInt8](content.utf8)

//        let iv = Data.randomBytes(count: 16).bytes
//        let utf8Content = Data(content.utf8).bytes
        guard let encryptedMessage = AESEncrypt(data: utf8Content, iv: iv, sharedSecret: sharedSecret) else {
            throw NIP04EncryptingError.encryptionError
        }

        return encodeDMBase64(content: encryptedMessage.bytes, iv: iv)
    }

    /// Produces a `String` containing `encryptedContent` that has been decrypted using a recipient's `privateKey` and a sender's `publicKey`.
    /// This function can `throw` in the case of a failure to create a shared secret, a failure to successfully encrypt, or an invalid `publicKey`.

    /// - Parameters:
    ///   - encryptedContent: The content to decrypt.
    ///   - privateKey: The private key of the receiver.
    ///   - publicKey: The public key of the sender.
    /// - Returns: The un-encrypted message.
    public func decrypt(encryptedContent message: String, privateKey: String, publicKey: String) throws -> String {
        guard let sharedSecret = try? getSharedSecret(privateKey: privateKey, recipient: publicKey) else {
            throw EventCreatingError.invalidInput
        }

        let (encryptedContentData, ivContentData) = try parseNIP04Payload(message)

        guard let decryptedContentData = AESDecrypt(data: encryptedContentData.bytes, iv: ivContentData.bytes, sharedSecret: sharedSecret),
            let decryptedMessage = String(data: decryptedContentData, encoding: .utf8)
        else {
            throw NIP04EncryptingError.decryptionError
        }

        return decryptedMessage
    }

    /// Splits a NIP-04 payload of the form `<base64 ciphertext>?iv=<base64 16-byte IV>`.
    ///
    /// Anything else (missing or different `iv=` marker, extra `?` sections, invalid base64,
    /// empty ciphertext, or an IV that is not one AES block long) is rejected.
    func parseNIP04Payload(_ message: String) throws -> (ciphertext: Data, iv: Data) {
        let sections = message.split(separator: "?", omittingEmptySubsequences: false)
        guard sections.count == 2 else {
            throw NIP04EncryptingError.decryptionError
        }

        let ivPrefix = "iv="
        let ivSection = sections[1]
        guard ivSection.hasPrefix(ivPrefix) else {
            throw NIP04EncryptingError.decryptionError
        }

        guard let ciphertext = Data(base64Encoded: String(sections[0])),
            !ciphertext.isEmpty,
            let iv = Data(base64Encoded: String(ivSection.dropFirst(ivPrefix.count))),
            iv.count == kCCBlockSizeAES128
        else {
            throw NIP04EncryptingError.decryptionError
        }

        return (ciphertext, iv)
    }

    private func getSharedSecret(privateKey: String, recipient pubkey: String) throws -> [UInt8] {
        guard let privateKeyData = privateKey.hexDecoded else {
            throw NIP04EncryptingError.privateKeyInvalid
        }
        let privateKeyBytes = [UInt8](privateKeyData)
        let publicKeyBytes = try preparePublicKeyBytes(from: pubkey)

        let recipientPublicKey = try parsePublicKey(from: publicKeyBytes)
        return try computeSharedSecret(using: recipientPublicKey, and: privateKeyBytes)
    }

    private func preparePublicKeyBytes(from pubkey: String) throws -> [UInt8] {
        guard let pubkeyData = pubkey.hexDecoded else {
            throw NIP04EncryptingError.pubkeyInvalid
        }
        var bytes = [UInt8](pubkeyData)
        bytes.insert(2, at: 0)
        return bytes
    }

    private func parsePublicKey(from bytes: [UInt8]) throws -> secp256k1_pubkey {
        var recipientPublicKey = secp256k1_pubkey()
        guard secp256k1_ec_pubkey_parse(secp256k1.Context.rawRepresentation, &recipientPublicKey, bytes, bytes.count) != 0 else {
            throw NIP04EncryptingError.pubkeyInvalid
        }
        return recipientPublicKey
    }

    private func computeSharedSecret(using publicKey: secp256k1_pubkey, and privateKeyBytes: [UInt8]) throws -> [UInt8] {
        var sharedSecret = [UInt8](repeating: 0, count: 32)
        var mutablePublicKey = publicKey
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
            throw NIP04EncryptingError.unsuccessfulExponentiation
        }
        return sharedSecret
    }

    private func AESDecrypt(data: [UInt8], iv: [UInt8], sharedSecret: [UInt8]) -> Data? {
        AESOperation(operation: CCOperation(kCCDecrypt), data: data, iv: iv, sharedSecret: sharedSecret)
    }

    private func AESEncrypt(data: [UInt8], iv: [UInt8], sharedSecret: [UInt8]) -> Data? {
        AESOperation(operation: CCOperation(kCCEncrypt), data: data, iv: iv, sharedSecret: sharedSecret)
    }

    private func encodeDMBase64(content: [UInt8], iv: [UInt8]) -> String {
        let contentBase64 = Data(content).base64EncodedString()
        let ivBase64 = Data(iv).base64EncodedString()
        return contentBase64 + "?iv=" + ivBase64
    }

    private func AESOperation(operation: CCOperation, data: [UInt8], iv: [UInt8], sharedSecret: [UInt8]) -> Data? {
        let dataLength = data.count
        let blockSize = kCCBlockSizeAES128
        let len = Int(dataLength) + blockSize
        var decryptedData = [UInt8](repeating: 0, count: len)

        let keyLength = size_t(kCCKeySizeAES256)
        if sharedSecret.count != keyLength {
            assert(false, "unexpected shared_sec len: \(sharedSecret.count) != 32")
            return nil
        }

        let algorithm: CCAlgorithm = UInt32(kCCAlgorithmAES128)
        let options: CCOptions = UInt32(kCCOptionPKCS7Padding)

        var numberOfBytesDecrypted: size_t = 0

        let status = CCCrypt(
            operation,
            algorithm,
            options,
            sharedSecret,
            keyLength,
            iv,
            data,
            dataLength,
            &decryptedData,
            len,
            &numberOfBytesDecrypted
        )

        if UInt32(status) != UInt32(kCCSuccess) {
            return nil
        }

        return Data(bytes: decryptedData, count: numberOfBytesDecrypted)
    }
}
