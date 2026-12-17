// Adapted from nostr-sdk-ios (https://github.com/nostr-sdk/nostr-sdk-ios),
// Sources/NostrSDK/WebSocket.swift.
// Copyright (c) 2023 Nostr SDK. Used under the MIT License; see
// THIRD_PARTY_NOTICES.md. Modifications are licensed under AGPL-3.0.

import Combine
import Foundation

/// An enumeration of various types of socket events.
public enum WebSocketEvent: CustomStringConvertible {
    /// Indicates that the socket has been successfully connected.
    case connected

    /// Indicates that a message has been received through the connection.
    case message(URLSessionWebSocketTask.Message)

    /// Indicates that the socket has been disconnected and includes the closure type and reason.
    case disconnected(URLSessionWebSocketTask.CloseCode, String?)

    /// Indicates that an error has occurred with the conection.
    case error(Error)

    public var description: String {
        switch self {
        case .connected:
            return "Connected."
        case .message(let message):
            return "Received message: \(message)"
        case .disconnected(let closeCode, let reason):
            return "Disconnected. close code: \(closeCode), reason: \(String(describing: reason))"
        case .error(let error):
            return "Error: \(error)"
        }
    }
}

enum WebSocketDisconnectReason: String {
    case clientDisconnect = "client disconnect"
    case forceReconnect = "force reconnect"
}

/// An object that manages the socket connection to a server.
public final class WebSocket: NSObject, URLSessionWebSocketDelegate {

    /// The server's URL.
    let url: URL

    private let session: URLSession
    private lazy var webSocketTask: URLSessionWebSocketTask = {
        let task = buildWebsocketTask(url: url)
        return task
    }()

    private var pingTimer: DispatchSourceTimer?
    private var _isPingError = false

    /// A channel through which socket events are reported.
    public let subject = PassthroughSubject<WebSocketEvent, Never>()

    public weak var delegate: WebSocketDelegate?

    deinit {
        NostrLog.debug("WebSocket deinit")
    }

    /// Initializes a ``WebSocket`` with a provided server URL and optionally, a ``URLSession``.
    /// - Parameters:
    ///   - url: The URL of the server to connect to.
    ///   - session: The session in which to make the socket connection. If not provided, the standard one will be used.
    public init(_ url: URL, session: URLSession = .shared) {
        self.url = url
        self.session = session
    }

    /// Establishes a connection with the server at the configured URL.
    public func connect() {
        resume()
    }

    /// Disconnects the socket from the server.
    /// - Parameters:
    ///   - closeCode: The type of closure that is being requested.
    ///   - reason: The reason for the closure.
    public func disconnect(closeCode: URLSessionWebSocketTask.CloseCode = .normalClosure, reason: Data? = nil) {
        webSocketTask.cancel(with: closeCode, reason: reason)

        // Recreating the task here prevents the WebSocket from being released,
        // so the reset remains intentionally disabled.
        // let task = session.webSocketTask(with: url)
        // task.delegate = self
        // webSocketTask = task

        let reasonString: String?
        if let reason {
            reasonString = String(data: reason, encoding: .utf8)
        } else {
            reasonString = nil
        }
        subject.send(.disconnected(closeCode, reasonString))
    }

    /// Reconnects the socket to the server.
    func reconnect() {
        let reason = WebSocketDisconnectReason.forceReconnect
        webSocketTask.cancel(with: .normalClosure, reason: reason.rawValue.data(using: .utf8))
        NostrLog.error("⁉️⁉️ WebSocket cancel, reason: \(reason.rawValue)")

        let task = buildWebsocketTask(url: url)
        webSocketTask = task
        connect()
    }

    /// Sends a message through the socket to the server.
    /// - Parameter message: The message to send to the server.
    func send(_ message: URLSessionWebSocketTask.Message) {
        webSocketTask.send(message) { [weak self] error in
            if let error {
                self?.subject.send(.error(error))
            }
        }
    }

    private func resume() {
        webSocketTask.receive { [weak self] result in
            switch result {
            case .success(let message):
                self?.subject.send(.message(message))
                self?.resume()
            case .failure(let error):
                self?.subject.send(.error(error))
            }
        }

        webSocketTask.resume()

    }

    private func sendPing() {
        if _isPingError {
            pingTimer?.cancel()
            return
        }
        webSocketTask.sendPing { [weak self] error in
            if let error = error {
                NostrLog.error("❌❌ WebSocket sendPing error: \(error)")
                self?._isPingError = true
                self?.pingTimer?.cancel()
            }
        }
    }

    private func startPingTimer() {
        let timer = DispatchSource.makeTimerSource()
        timer.schedule(deadline: .now(), repeating: 30)
        timer.setEventHandler { [weak self] in
            self?.sendPing()
        }
        pingTimer = timer
        timer.resume()
    }

    private func buildWebsocketTask(url: URL) -> URLSessionWebSocketTask {
        let urlRequest = delegate?.prepareRequest(url: url) ?? URLRequest(url: url)
        let task = session.webSocketTask(with: urlRequest)
        if #available(macOS 12.0, *) {
            task.delegate = self
        }
        return task
    }

    // MARK: - URLSessionWebSocketDelegate

    public func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol theProtocol: String?) {
        subject.send(.connected)
        startPingTimer()
    }

    public func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        disconnect(closeCode: closeCode, reason: reason)
    }
}

public protocol WebSocketDelegate: AnyObject {
    func prepareRequest(url: URL) -> URLRequest?
}
