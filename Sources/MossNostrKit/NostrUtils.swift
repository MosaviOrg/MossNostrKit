import Foundation

public class NostrUtils {
    /// Creates a display value for a user who does not have a username.
    /// npub1abcd1234567890 -> abcd:7890
    /// - Parameter pubkey: npubkey or hex pubkey
    public static func shortenPubkey(_ pubkey: String) -> String {
        // npubkey length is 63 or hex pubkey length is 64
        if pubkey.count < 63 {
            return pubkey
        }
        // test pubkey start with npub
        var npub = pubkey
        // start with `npub`
        if !pubkey.hasPrefix(Nostr.publicKeyPrefix) {
            // transform hex pubkey to npub
            if let publicKey = PublicKey(hex: pubkey) {
                npub = publicKey.npub
            }
        }
        // remove `npub1`
        npub.removeFirst(5)

        let prefix = npub.prefix(4)
        let suffix = npub.suffix(4)
        return "\(prefix):\(suffix)"
    }

    public static func getHexString(_ length: Int) -> String {
        var result = ""
        let characters = "0123456789abcdefghijklmnopqrstuvwxyz"
        for _ in 0..<length {
            let randomCharacter = characters.randomElement() ?? "0"
            result += String(randomCharacter)
        }
        return result
    }
    /// Generates a 64-character event identifier with 16 leading zeros.
    public static func generateEventId() -> String {
        return "0000000000000000" + NostrUtils.getHexString(48)
    }

    /// Extracts a public key from a supported Nostr URL or identifier.
    public static func parseToPubkey(_ keyword: String?) throws -> String? {
        guard let keyword else {
            return nil
        }
        var bech32String: String?
        var searchPubkey: String?

        if keyword.hasPrefix(Nostr.nostrPrefix), let kw = keyword.split(separator: ":").last {
            bech32String = String(kw)
        } else if keyword.hasPrefix(Nostr.publicKeyPrefix) {
            bech32String = keyword
        } else if keyword.hasPrefix(Nostr.profilePrefix) {
            bech32String = keyword
        }

        guard let bech32Str = bech32String else {
            return nil
        }

        let (_, data) = try Nip19.decode(bech32Str)
        switch data {
        case .npub(let pubkey):
            // Handle an npub identifier.
            searchPubkey = pubkey
        case .nprofile(let profilePointer):
            // Handle an nprofile identifier.
            searchPubkey = profilePointer.pubkey
        default:
            // Ignore unsupported identifier types.
            break
        }

        return searchPubkey
    }

    /// Sorts and concatenates array elements before hashing them.
    public static func sortedJoinedHash(_ arr: [String]) -> String {
        // Sort the values.
        let sortedArray = arr.sorted { $0 < $1 }
        // Concatenate the sorted values.
        let joinedString = sortedArray.joined(separator: "")
        // Return the SHA-256 hash of the concatenated value.
        return joinedString.sha256()
    }
}
