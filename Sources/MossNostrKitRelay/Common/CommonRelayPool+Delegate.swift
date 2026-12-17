import Foundation
import MossNostrKit

extension CommonRelayPool: RelayPoolDelegate {
    public func relayStateDidChange(_ relay: any RelayProtocol, state: RelayState) {
        relayStateChanged.send(relay)
    }

    public func relayPool(_ relayPool: any RelayPoolProtocol, didReceive event: RelayEvent) {
        subscribeEvents.send(event)
    }

    public func relayPool(_ relayPool: any RelayPoolProtocol, didSendEvent event: RelaySendEvent) {
        didSendEvent.send(event)
        queue.async { [weak self] in
            self?.handleSendEvent(event, relayPool: relayPool)
        }
    }

    public func relayPool(_ relayPool: any RelayPoolProtocol, didEose event: RelayEoseEvent) {
        didEoseEvent.send(event)
    }

    public func prepareRequest(url: URL) -> URLRequest? {
        configuration.requestPreparer(url)
    }

    private func handleSendEvent(_ event: RelaySendEvent, relayPool: any RelayPoolProtocol) {
        if event.success {
            publishCompletionStore.completeSuccess(eventId: event.eventId, value: event)
            return
        }

        let recorded = publishCompletionStore.recordFailure(
            eventId: event.eventId,
            connectableRelayCount: relayPool.connectableRelayCount,
            message: event.description
        )
        if recorded {
            NostrLog.error("CommonRelayPool publish failed: \(event.description)")
        }
    }
}
