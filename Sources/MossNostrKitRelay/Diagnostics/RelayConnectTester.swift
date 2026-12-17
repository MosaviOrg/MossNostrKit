import Combine
import Foundation

public struct RelayConnectResult {
    public let relayURL: URL
    public let state: Relay.State
    public let speed: Int?
}

public struct ConnectListener {
    public let relayURL: URL
    public let timer: Timer
    public let socketSubscription: AnyCancellable
    let socket: WebSocket
}

/// Tests a Relay WebSocket connection without depending on application authentication state.
public final class RelayConnectTester {
    public typealias RequestPreparer = (URL) -> URLRequest?

    public private(set) var resultCache: [URL: RelayConnectResult] = [:]
    @Published public private(set) var result = PassthroughSubject<RelayConnectResult, Never>()

    enum ConnectionError: Error {
        case timeout
    }

    private let connectTimeout: TimeInterval
    private let requestPreparer: RequestPreparer
    private var connectListeners: [URL: ConnectListener] = [:]

    public init(
        connectTimeout: TimeInterval = 10,
        requestPreparer: @escaping RequestPreparer = { URLRequest(url: $0) }
    ) {
        self.connectTimeout = connectTimeout
        self.requestPreparer = requestPreparer
    }

    deinit {
        connectListeners.forEach { key, _ in
            cancelConnect(url: key)
        }
    }

    public func test(relayURL: URL) {
        if let cachedResult = resultCache[relayURL] {
            result.send(cachedResult)
            return
        }

        sendResult(relayURL: relayURL, state: .connecting)
        let start = Date()
        let socket = WebSocket(relayURL)
        socket.delegate = self
        let socketSubscription = socket.subject.sink { [weak self] event in
            switch event {
            case .connected, .message:
                let speed = Int(Date().timeIntervalSince(start) * 1_000)
                self?.sendResult(relayURL: relayURL, state: .connected, speed: speed)
            case .error(let error):
                self?.sendResult(relayURL: relayURL, state: .error(error))
            default:
                break
            }
            self?.cancelConnect(url: relayURL)
        }

        let timer = createTimer(url: relayURL)
        socket.connect()
        connectListeners[relayURL] = ConnectListener(
            relayURL: relayURL,
            timer: timer,
            socketSubscription: socketSubscription,
            socket: socket
        )
    }

    private func sendResult(relayURL: URL, state: Relay.State, speed: Int? = nil) {
        let value = RelayConnectResult(relayURL: relayURL, state: state, speed: speed)
        resultCache[relayURL] = value
        result.send(value)
    }

    private func createTimer(url: URL) -> Timer {
        let timer = Timer(timeInterval: connectTimeout, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.cancelConnect(url: url)
            self.sendResult(relayURL: url, state: .error(ConnectionError.timeout))
        }
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    private func cancelConnect(url: URL) {
        guard let listener = connectListeners[url] else { return }
        listener.timer.invalidate()
        listener.socketSubscription.cancel()
        listener.socket.disconnect()
        connectListeners.removeValue(forKey: url)
    }
}

extension RelayConnectTester: WebSocketDelegate {
    public func prepareRequest(url: URL) -> URLRequest? {
        requestPreparer(url)
    }
}
