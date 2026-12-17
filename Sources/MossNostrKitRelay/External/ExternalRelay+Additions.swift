import Foundation
import MossNostrKit

extension ExternalRelay: Hashable {
    public static func == (lhs: ExternalRelay, rhs: ExternalRelay) -> Bool {
        lhs.identityURL == rhs.identityURL
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(identityURL)
    }
}

extension ExternalRelay: Comparable {
    public static func < (lhs: ExternalRelay, rhs: ExternalRelay) -> Bool {
        lhs.identityURL.absoluteString < rhs.identityURL.absoluteString
    }
}

extension ExternalRelay: CustomStringConvertible {
    public var description: String {
        "ExternalRelay: \(url.absoluteString) state: \(state)"
    }
}

extension ExternalRelay: RelayProtocol {}
