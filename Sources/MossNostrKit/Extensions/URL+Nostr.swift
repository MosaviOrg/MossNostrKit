// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/RelayURLValidating.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Foundation

extension URL {

    /// Normalize self
    func normalize() -> URL? {
        if let urlStr = Self.normalizeURL(self.absoluteString) {
            return .init(string: urlStr)
        }
        return nil
    }

    /// Normalizes a URL string into a canonical form.
    static func normalizeURL(_ url: String) -> String? {
        var url = url.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)

        // Handle repeated prefixes using regex
        let protocols = ["wss://", "ws://", "http://", "https://"]
        do {
            for el in protocols {
                let regex = try NSRegularExpression(pattern: "(\(el))+", options: .caseInsensitive)
                url = regex.stringByReplacingMatches(in: url, options: [], range: NSRange(location: 0, length: url.count), withTemplate: el)
            }
        } catch {
            return nil
        }

        guard var urlComponents = URLComponents(string: url) else {
            return nil
        }
        urlComponents.path = urlComponents.path.replacingOccurrences(of: "/+", with: "/", options: .regularExpression)
        if urlComponents.path.hasSuffix("/") {
            urlComponents.path.removeLast()
        }
        if (urlComponents.port == 80 && urlComponents.scheme == "ws") ||
            (urlComponents.port == 443 && urlComponents.scheme == "wss") ||
            (urlComponents.port == 80 && urlComponents.scheme == "http") ||
            (urlComponents.port == 443 && urlComponents.scheme == "https") {
            urlComponents.port = nil
        }
        urlComponents.queryItems?.sort(by: { $0.name < $1.name })
        urlComponents.fragment = nil

        return urlComponents.url?.absoluteString.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Validates Self is well-formatted as a relay URL and returns it if it is valid.
    /// - Returns: The ``URL`` of the relay if it is well-formatted.
    public func validateRelayURL() throws -> URL {
        return try URL.validateRelayURL(self)
    }

    /// Validates that a URL is well-formatted as a relay URL and returns it if it is valid.
    /// - Parameters:
    ///   - relayURL: The URL of the relay.
    /// - Returns: The ``URL`` of the relay if it is well-formatted.
    /// - Throws: URLError.Code.badURL,  RelayURLError.invalidScheme
    public static func validateRelayURL(_ relayURL: URL) throws -> URL {
        guard let components = URLComponents(url: relayURL, resolvingAgainstBaseURL: false) else {
            throw URLError(.badURL)
        }

        guard components.scheme == "wss" || components.scheme == "ws" else {
            throw RelayURLError.invalidScheme
        }

        guard let host = components.host, host.count > 0 else {
            throw RelayURLError.emptyHost
        }

        return relayURL
    }
}
