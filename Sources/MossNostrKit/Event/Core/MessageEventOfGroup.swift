public protocol MessageEventOfGroup: MessageEvent {}

public extension MessageEventOfGroup {
    var genPubkey: String {
        firstValueForTagName(.pubkey) ?? ""
    }
}
