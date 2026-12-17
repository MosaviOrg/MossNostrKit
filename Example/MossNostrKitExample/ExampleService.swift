import Foundation
import MossNostrKit

struct RelayConnectionInput {
    let relayURL: URL
    let keyPair: KeyPair
}

enum ExampleServiceError: LocalizedError {
    case invalidRelayURL
    case invalidPrivateKey

    var errorDescription: String? {
        switch self {
        case .invalidRelayURL:
            return "Enter a valid ws:// or wss:// Relay URL."
        case .invalidPrivateKey:
            return "Enter a valid nsec or 64-character hexadecimal private key."
        }
    }
}

struct ExampleService: EventCreate, EventVerifying {
    func makeConnectionInput(
        relayURL: String,
        privateKey: String
    ) throws -> RelayConnectionInput {
        let relayValue = relayURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: relayValue),
              (try? url.validateRelayURL()) != nil else {
            throw ExampleServiceError.invalidRelayURL
        }

        let privateKeyValue = privateKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let keyPair: KeyPair?
        if privateKeyValue.hasPrefix(Nostr.privateKeyPrefix) {
            keyPair = KeyPair(nsec: privateKeyValue)
        } else {
            keyPair = KeyPair(privateKeyHex: privateKeyValue)
        }

        guard let keyPair else {
            throw ExampleServiceError.invalidPrivateKey
        }

        return RelayConnectionInput(relayURL: url, keyPair: keyPair)
    }

    func createTextNote(content: String, signedBy keyPair: KeyPair) throws -> TextNoteEvent {
        let event = try CreateTextNote(withContent: content, signedBy: keyPair)
        try verifyEvent(event)
        return event
    }
}
