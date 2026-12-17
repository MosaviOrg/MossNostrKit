import Combine
import Foundation
import MossNostrKit
import MossNostrKitRelay

enum ExampleConnectionState: Equatable {
    case disconnected
    case connecting
    case connected
    case failed
}

@MainActor
final class ExampleViewModel: ObservableObject {
    @Published var relayURL = ""
    @Published var privateKey = ""
    @Published var eventContent = "Hello from MossNostrKit"

    @Published private(set) var connectionState: ExampleConnectionState = .disconnected
    @Published private(set) var statusMessage = "Enter a Relay URL and private key."
    @Published private(set) var lastEventID: String?

    private let service: ExampleService
    private var relay: Relay?
    private var keyPair: KeyPair?
    private var pendingEventID: String?
    private var subscriptions = Set<AnyCancellable>()

    init(service: ExampleService = ExampleService()) {
        self.service = service
    }

    var canConnect: Bool {
        connectionState != .connecting
            && connectionState != .connected
            && !relayURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !privateKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var canDisconnect: Bool {
        relay != nil
    }

    var canSend: Bool {
        connectionState == .connected && relay != nil && keyPair != nil
    }

    func connect() {
        do {
            let input = try service.makeConnectionInput(
                relayURL: relayURL,
                privateKey: privateKey
            )
            let relay = try Relay(url: input.relayURL)

            tearDownRelay()
            self.relay = relay
            keyPair = input.keyPair
            privateKey = ""
            lastEventID = nil
            pendingEventID = nil
            observe(relay)

            connectionState = .connecting
            statusMessage = "Connecting to \(input.relayURL.absoluteString)…"
            relay.connect()
        } catch {
            connectionState = .failed
            statusMessage = error.localizedDescription
        }
    }

    func disconnect() {
        tearDownRelay()
        connectionState = .disconnected
        statusMessage = "Disconnected."
    }

    func sendTextNote() {
        guard let relay, let keyPair else {
            statusMessage = "Connect to a Relay before sending an event."
            return
        }

        do {
            let event = try service.createTextNote(
                content: eventContent,
                signedBy: keyPair
            )
            try relay.publishEvent(event)

            pendingEventID = event.id
            lastEventID = event.id
            statusMessage = "Event sent. Waiting for the Relay response…"
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func observe(_ relay: Relay) {
        relay.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.handleRelayState(state, url: relay.url)
            }
            .store(in: &subscriptions)

        relay.sendEvents
            .receive(on: DispatchQueue.main)
            .sink { [weak self] result in
                self?.handleSendResult(result)
            }
            .store(in: &subscriptions)
    }

    private func handleRelayState(_ state: RelayState, url: URL) {
        switch state {
        case .notConnected:
            connectionState = .disconnected
            statusMessage = "Disconnected from \(url.absoluteString)."
        case .connecting, .attemptReconnecting:
            connectionState = .connecting
            statusMessage = "Connecting to \(url.absoluteString)…"
        case .connected:
            connectionState = .connected
            statusMessage = "Connected to \(url.absoluteString)."
        case .error(let error):
            connectionState = .failed
            statusMessage = "Relay connection failed: \(error.localizedDescription)"
        case .unavailable:
            connectionState = .failed
            statusMessage = "Relay is unavailable."
        }
    }

    private func handleSendResult(_ result: RelaySendEvent) {
        guard result.eventId == pendingEventID else {
            return
        }

        pendingEventID = nil
        if result.success {
            statusMessage = "Relay accepted event \(result.eventId)."
        } else {
            let reason = result.message ?? "No rejection reason was provided."
            statusMessage = "Relay rejected the event: \(reason)"
        }
    }

    private func tearDownRelay() {
        relay?.disconnect()
        subscriptions.removeAll()
        relay = nil
        keyPair = nil
        pendingEventID = nil
    }
}
