import Foundation

/// Checks events received from a relay before they reach the app.
///
/// An event is accepted only when its `id` equals the id computed from its content and its
/// signature is a valid Schnorr signature of that id by `pubkey`. A relay, or anyone able to
/// write into one, could otherwise deliver events that claim another user's public key.
///
/// The same event often arrives from several relays and subscriptions, so successful signature
/// checks are remembered for a bounded number of events. The id is recomputed for every event,
/// so a cached result is only reused for exactly the same id, public key and signature.
public final class ReceivedEventVerifier: EventVerifying {
    public static let shared = ReceivedEventVerifier()

    private let capacity: Int
    private let lock = NSLock()
    private var verified = Set<String>()
    private var order: [String] = []
    private var nextEvictionIndex = 0

    public init(capacity: Int = 4096) {
        self.capacity = max(1, capacity)
    }

    /// Returns true when the event's id and signature are valid.
    public func isValid(_ event: NostrEvent) -> Bool {
        guard event.id == event.calculatedId, let signature = event.signature else {
            return false
        }
        let key = "\(event.id)|\(event.pubkey)|\(signature)"
        if contains(key) {
            return true
        }
        do {
            try verifySignature(signature, for: event.id, withPublicKey: event.pubkey)
        } catch {
            return false
        }
        remember(key)
        return true
    }

    private func contains(_ key: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return verified.contains(key)
    }

    private func remember(_ key: String) {
        lock.lock()
        defer { lock.unlock() }
        guard !verified.contains(key) else { return }
        if order.count < capacity {
            order.append(key)
        } else {
            // Oldest-first replacement once the cache is full.
            verified.remove(order[nextEvictionIndex])
            order[nextEvictionIndex] = key
            nextEvictionIndex = (nextEvictionIndex + 1) % capacity
        }
        verified.insert(key)
    }
}
