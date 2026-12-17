import Foundation

public protocol NIP44v2EncryptedWithIdentifierEvent: NostrEvent, ParameterizedReplaceableEvent, NIP44v2Encrypting {}

public extension NIP44v2EncryptedWithIdentifierEvent {
    /// Returns the counterparty's public key from the event's perspective.
    /// - Parameter myPubkey: The current user's public key.
    /// - Returns: The counterparty's public key.
    func getCounterpartPubkey(myPubkey: String) -> String? {
        // Sent events identify the counterparty in the recipient tag.
        if pubkey == myPubkey {
            return identifier
        } else {
            // Received events identify the counterparty as the event author.
            return pubkey
        }
    }

    /// Decrypts the event content.
    /// - Parameter keypair: KeyPair
    func decryptedContent(using keypair: KeyPair) throws -> String {
        let myPubkey = keypair.publicKeyHex
        // Resolve the counterparty's public key.
        let counterpartPubkey = getCounterpartPubkey(myPubkey: myPubkey)

        guard let counterpartPubkey else {
            throw NIP44v2EncryptingError.publicKeyInvalid
        }

        let decryptedContentStr = try decrypt(payload: content, privateKeyA: keypair.privateKeyHex, publicKeyB: counterpartPubkey)
        return decryptedContentStr
    }
}

public protocol NIP44v2EncryptedWithPtagEvent: NostrEvent, NIP44v2Encrypting {}
extension NIP44v2EncryptedWithPtagEvent {
    func getCounterpartPubkey(myPubkey: String) -> String? {
        // Sent events identify the counterparty in the recipient tag.
        if pubkey == myPubkey {
            return firstValueForTagName(.pubkey)
        } else {
            // Received events identify the counterparty as the event author.
            return pubkey
        }
    }
    /// Decrypts the event content.
    /// - Parameter keypair: KeyPair
    public func decryptedContent(using keypair: KeyPair) throws -> String {
        let myPubkey = keypair.publicKeyHex
        // Resolve the counterparty's public key.
        let counterpartPubkey = getCounterpartPubkey(myPubkey: myPubkey)

        guard let counterpartPubkey else {
            throw NIP44v2EncryptingError.publicKeyInvalid
        }

        let decryptedContentStr = try decrypt(payload: content, privateKeyA: keypair.privateKeyHex, publicKeyB: counterpartPubkey)
        return decryptedContentStr
    }
}
