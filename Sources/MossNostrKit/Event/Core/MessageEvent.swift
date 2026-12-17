import Foundation

public protocol MessageEvent: NostrEvent {}
extension MessageEvent {
    /// The identifier of the referenced message.
    public var parentId: String? {
        firstValueForTagName(.event)
    }
    /// The message type.
    public var type: Int {
        if let str = firstValueForTagName(.messageType), let num = Int(str) {
            return num
        } else {
            return 1
        }
    }
}
