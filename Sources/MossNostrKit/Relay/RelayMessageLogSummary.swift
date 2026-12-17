import Foundation

/// Builds log-safe one-line summaries of relay protocol messages.
///
/// A summary keeps only the message type, identifiers and counts. Filter contents (pubkeys,
/// tags, search terms), event content, tags, signatures and free-form relay text are left out,
/// so the summary can go to persistent logs without exposing what a user subscribed to or sent.
public enum RelayMessageLogSummary {

    /// Summarizes a relay protocol message (a JSON array such as `["REQ", ...]` or `["EVENT", ...]`).
    public static func summarize(_ text: String) -> String {
        let byteCount = text.utf8.count
        guard let data = text.data(using: .utf8),
            let array = try? JSONSerialization.jsonObject(with: data) as? [Any],
            let type = array.first as? String
        else {
            return "unparsed bytes=\(byteCount)"
        }

        let rest = Array(array.dropFirst())
        let firstString = rest.first as? String
        var parts = [type]

        switch type {
        case "REQ", "COUNT":
            if let firstString {
                parts.append("sub=\(firstString)")
            }
            parts.append("filters=\(rest.filter { $0 is [String: Any] }.count)")
        case "CLOSE", "CLOSED", "EOSE":
            if let firstString {
                parts.append("sub=\(firstString)")
            }
        case "EVENT":
            // Outgoing: ["EVENT", event]. Incoming: ["EVENT", subscriptionId, event].
            if rest.count > 1, let firstString {
                parts.append("sub=\(firstString)")
            }
            if let event = rest.last as? [String: Any] {
                parts.append(contentsOf: eventSummary(event))
            }
        case "EVENTS":
            parts.append("events=\(((rest.first as? [Any]) ?? rest).count)")
        case "OK":
            if let firstString {
                parts.append("id=\(firstString)")
            }
            if rest.count > 1, let accepted = rest[1] as? Bool {
                parts.append("accepted=\(accepted)")
            }
        case "AUTH":
            if let event = rest.first as? [String: Any] {
                parts.append(contentsOf: eventSummary(event))
            }
        default:
            break
        }

        parts.append("bytes=\(byteCount)")
        return parts.joined(separator: " ")
    }

    private static func eventSummary(_ event: [String: Any]) -> [String] {
        var parts: [String] = []
        if let id = event["id"] as? String {
            parts.append("id=\(id)")
        }
        if let kind = event["kind"] as? Int {
            parts.append("kind=\(kind)")
        }
        return parts
    }
}

extension RequestMsg {
    /// A log-safe summary of this request; see ``RelayMessageLogSummary``.
    public var logSummary: String {
        RelayMessageLogSummary.summarize(text)
    }
}
