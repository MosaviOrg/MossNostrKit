import Foundation

/// An encoded request waiting to be sent to a relay.
public struct RequestMsg {
    let id = UUID()
    public let text: String
    public let isPushIntoQueue: Bool

    public init(text: String, isPushIntoQueue: Bool = true) {
        self.text = text
        self.isPushIntoQueue = isPushIntoQueue
    }
}
