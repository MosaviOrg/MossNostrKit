extension NostrEvent {
    /// Converts a base event into its typed event class when the kind is known.
    public func convertToSubEvent() -> NostrEvent {
        guard type(of: self) == NostrEvent.self,
              let eventType = EventTypeResolver.resolve(kind) else {
            return self
        }

        return eventType.init(
            id: id,
            pubkey: pubkey,
            createdAt: createdAt,
            kind: kind,
            tags: tags,
            content: content,
            signature: signature
        )
    }
}
