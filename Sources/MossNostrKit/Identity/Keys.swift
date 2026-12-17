// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/Keys.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation
import secp256k1

/// Nostr Key(Private & Public) Pair struct
public struct KeyPair {

    let publicKey: PublicKey
    private let privateKey: secp256k1.Signing.PrivateKey

    public var privateKeyHex: HexNostrID {
        privateKey.dataRepresentation.hexString
    }
    public var publicKeyHex: HexNostrID {
        publicKey.hex
    }
    public var nsec: String {
        Bech32.encode(Nostr.privateKeyPrefix, baseEightData: privateKey.dataRepresentation)
    }
    public var npub: String {
        publicKey.npub
    }

    public init?() {
        guard let key = try? secp256k1.Signing.PrivateKey() else {
            return nil
        }

        self.init(privateKeyHex: key.dataRepresentation.hexString)
    }
    public init?(privateKeyHex: String) {
        guard let decoded = privateKeyHex.hexDecoded else {
            return nil
        }

        do {
            privateKey = try .init(dataRepresentation: decoded)
        } catch {
            return nil
        }

        publicKey = PublicKey(xonlyKey: privateKey.publicKey.xonly)
    }

    public init?(nsec: String) {
        do {
            let (humanReadablePart, checksum) = try Bech32.decode(nsec)
            guard humanReadablePart == Nostr.privateKeyPrefix else {
                return nil
            }

            guard let converted = try? checksum.base8FromBase5() else {
                return nil
            }

            privateKey = try .init(dataRepresentation: converted)
            publicKey = PublicKey(xonlyKey: privateKey.publicKey.xonly)
        } catch {
            return nil
        }
    }
    public func sign(_ content: String) throws -> String {
        let privateKeyBytes = try privateKeyHex.bytes
        let signingKey = try secp256k1.Schnorr.PrivateKey(dataRepresentation: privateKeyBytes)
        var contentBytes = try content.bytes
        var randomBytes = [Int8](repeating: 0, count: 64)
        guard
            SecRandomCopyBytes(kSecRandomDefault, randomBytes.count, &randomBytes) == errSecSuccess
        else {
            fatalError("can't copy secure random data")
        }
        let signature = try signingKey.signature(message: &contentBytes, auxiliaryRand: &randomBytes)
        return signature.dataRepresentation.hexString
    }
}

extension KeyPair: CustomStringConvertible {
    public var description: String {
        "KeyPair(publicKeyHex: \(publicKeyHex))"
    }
}

/// Nost Public Key struct
public struct PublicKey {
    public var hex: HexAuthorID
    public let npub: String

    private let xonlyKey: secp256k1.Signing.XonlyKey

    public init?(hex: String) {
        do {
            let xonlyKey = try secp256k1.Signing.XonlyKey(dataRepresentation: hex.bytes, keyParity: 0)
            self.init(xonlyKey: xonlyKey)
        } catch {
            return nil
        }
    }

    public init?(npub: String) {
        self.init(bech32Encoded: npub, prefix: Nostr.publicKeyPrefix)
    }

    init(xonlyKey: secp256k1.Signing.XonlyKey) {
        self.xonlyKey = xonlyKey
        self.hex = Data(xonlyKey.bytes).hexString
        self.npub = Bech32.encode(Nostr.publicKeyPrefix, baseEightData: Data(xonlyKey.bytes))
    }

    private init?(bech32Encoded: String, prefix: String) {
        do {
            let (humanReadablePart, checksum) = try Bech32.decode(bech32Encoded)
            guard humanReadablePart == prefix else {
                print("error creating PublicKey: invalid human readable part")
                return nil
            }
            guard let converted = try? checksum.base8FromBase5() else {
                return nil
            }

            let xonlyKey = secp256k1.Signing.XonlyKey(dataRepresentation: converted, keyParity: 0)
            self.init(xonlyKey: xonlyKey)
        } catch {
            return nil
        }
    }
}
