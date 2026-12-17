import Foundation

/// Host-provided behavior that is intentionally kept outside the Relay SDK.
public struct CommonRelayPoolConfiguration {
    public typealias RequestPreparer = (URL) -> URLRequest?

    public let publishTimeout: TimeInterval
    let requestPreparer: RequestPreparer

    public init(
        publishTimeout: TimeInterval = 60,
        requestPreparer: @escaping RequestPreparer = { URLRequest(url: $0) }
    ) {
        self.publishTimeout = publishTimeout
        self.requestPreparer = requestPreparer
    }
}
