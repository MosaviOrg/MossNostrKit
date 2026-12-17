import Foundation

/// Known Nostr event kinds supported by this package.
public extension EventKind {
    // MARK: - Standard Nostr kinds

    static let metadata = EventKind(rawValue: 0)
    static let textNote = EventKind(rawValue: 1)
    static let directMessage = EventKind(rawValue: 4)
    static let deletion = EventKind(rawValue: 5)
    static let seal = EventKind(rawValue: 13)
    static let giftWrap = EventKind(rawValue: 1059)
    static let auth = EventKind(rawValue: 22242)
    static let applicationSpecificData = EventKind(rawValue: 30078)

    // MARK: - Application extension kinds

    static let voiceCallMsg = EventKind(rawValue: 104)
    static let groupVoiceCallMsg = EventKind(rawValue: 1004)
    static let burnAfterReadMsg = EventKind(rawValue: 1404)
    static let groupBARServerMsg = EventKind(rawValue: 1405)
    static let momentsPost = EventKind(rawValue: 3001)
    static let momentsReply = EventKind(rawValue: 3002)
    static let momentsLike = EventKind(rawValue: 3003)
    static let groupMetadata = EventKind(rawValue: 3040)
    static let groupMessage = EventKind(rawValue: 3042)
    static let groupBARMessage = EventKind(rawValue: 3048)
    static let channelMessage = EventKind(rawValue: 4001)
    static let contactRelationship = EventKind(rawValue: 39301)
    static let chatExtAttr = EventKind(rawValue: 39302)
    static let burnAfterReadTTL = EventKind(rawValue: 39306)
    static let teamMessage = EventKind(rawValue: 90001)
}
