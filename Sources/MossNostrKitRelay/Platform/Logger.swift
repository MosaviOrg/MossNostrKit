import Foundation
import MossNostrKit
import OSLog
#if canImport(Logger)
import Logger
#endif

/// Logging for the relay module.
///
/// `debug` output (raw relay traffic and other diagnostics) is only produced in DEBUG builds:
/// in Release it is dropped entirely and never reaches the persistent file log (`Log.shared`),
/// which can be attached to user feedback. Call sites still log relay messages through
/// `RelayMessageLogSummary` so even DEBUG logs carry no filter or event contents.
enum NostrLog {

    #if DEBUG
    private static let enableLogger = false
    private static let enableOSLog = true
    #else
    private static let enableLogger = true
    private static let enableOSLog = false
    #endif
    private static let subsystem = "MossNostrKitRelay"
    private static let NostrCategory = "Nostr"

    static func osLog(str: String) -> Logger {
        return Logger(subsystem: subsystem, category: NostrCategory)
    }

    static func debug(_ str: @autoclosure () -> String) {
        #if DEBUG
        let message = str()
        #if canImport(Logger)
        if enableLogger {
            Log.shared.debug(message)
        }
        #endif
        if enableOSLog {
            osLog(str: message).debug("\(message)")
        }
        #endif
    }

    static func error(_ str: String) {
        #if canImport(Logger)
        if enableLogger {
            Log.shared.error(str)
        }
        #endif
        if enableOSLog {
            osLog(str: str).error("\(str)")
        }
    }

    static func info(_ str: String) {
        #if canImport(Logger)
        if enableLogger {
            Log.shared.info(str)
        }
        #endif
        if enableOSLog {
            osLog(str: str).info("\(str)")
        }
    }
}

extension URLSessionWebSocketTask.Message {
    /// A log-safe summary of a WebSocket message; see `RelayMessageLogSummary`.
    var logSummary: String {
        switch self {
        case .string(let text):
            return RelayMessageLogSummary.summarize(text)
        case .data(let data):
            return "data bytes=\(data.count)"
        @unknown default:
            return "unknown message"
        }
    }
}
