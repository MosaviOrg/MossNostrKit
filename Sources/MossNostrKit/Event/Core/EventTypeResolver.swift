import Foundation

/// Resolves known event kinds to their typed event classes.
public enum EventTypeResolver {
    /// Returns the registered event class for a known kind.
    public static func resolve(_ kind: EventKind) -> NostrEvent.Type? {
        switch kind {
        case .metadata:
            return MetadataEvent.self
        case .textNote:
            return TextNoteEvent.self
        case .contactRelationship:
            return ContactRelationshipEvent.self
        case .chatExtAttr:
            return ChatExtAttrEvent.self
        case .applicationSpecificData:
            return ApplicationSpecificDataEvent.self
        case .directMessage:
            return DirectMessageEvent.self
        case .burnAfterReadMsg:
            return BurnAfterReadMsgEvent.self
        case .burnAfterReadTTL:
            return BurnAfterReadTTLEvent.self
        case .deletion:
            return DeletionEvent.self
        case .channelMessage:
            return ChannelMessageEvent.self
        case .giftWrap:
            return GiftWrapEvent.self
        case .seal:
            return SealEvent.self
        case .groupMetadata:
            return GroupMetadataEvent.self
        case .groupMessage:
            return GroupMessageEvent.self
        case .groupBARMessage:
            return GroupBARMessageEvent.self
        case .groupBARServerMsg:
            return GroupBARServerMsgEvent.self
        case .auth:
            return AuthEvent.self
        case .voiceCallMsg:
            return VoiceCallMsgEvent.self
        case .groupVoiceCallMsg:
            return GroupVoiceCallMsgEvent.self
        default:
            return nil
        }
    }
}
