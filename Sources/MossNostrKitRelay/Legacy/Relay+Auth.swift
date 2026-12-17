import Foundation

extension Relay: WebSocketDelegate {
    public func prepareRequest(url: URL) -> URLRequest? {
        return delegate?.prepareRequest(url: url)
    }
}
