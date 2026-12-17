import Foundation

/// [NIP-01](https://github.com/nostr-protocol/nips/blob/master/01.md)
/// The ids, authors, #e and #p filter lists MUST contain exact 64-character lowercase hex values.
public typealias HexNostrID = String

/// Alias for evnet ID
public typealias HexEventID = HexNostrID

/// Alias for author/key ID
public typealias HexAuthorID = HexNostrID

public extension HexNostrID {

    var isValidHexadecimal: Bool {
        let regex = "^[0-9a-fA-F]+$"
        return range(of: regex, options: .regularExpression) != nil
    }

    var isValidHex: Bool {
        if count != 64 {
            return false
        }
        return isValidHexadecimal
    }

    /// Return self is valid private key with Nsec prefix
    var isValidNsec: Bool {
        if !hasPrefix(Nostr.privateKeyPrefix) {
            return false
        }
        return KeyPair(nsec: self) != nil
    }

    /// Return self is valid private hex string
    var isValidPrivateHex: Bool {
        if count != 64 {
            return false
        }
        return KeyPair(privateKeyHex: self) != nil
    }

    /// Return self is valid public key with npub prefix
    var isValidNpub: Bool {
        if !hasPrefix(Nostr.publicKeyPrefix) {
            return false
        }
        return PublicKey(npub: self) != nil
    }

    /// Return self is valid public hex string
    var isValidPubkeyHex: Bool {
        if count != 64 {
            return false
        }
        return PublicKey(hex: self) != nil
    }
}
