import Foundation
import Network

/// Serves the remote control on the local network (ADR 0020): plain HTTP/1.1 over Network.framework.
/// Only listens, never connects on its own. Runs only during a talk; `beende()` closes everything.
public final class RemoteControlServer: @unchecked Sendable {
    public typealias CommandExecute = @Sendable (RemoteControl.Command) -> Void

    private let queue = DispatchQueue(label: "com.example.devdeck.remote-control")
    private let listener: NWListener
    private let command: CommandExecute
    // Everything below only on `warteschlange`.
    private var pairing: RemoteControl.Pairing
    private var state: RemoteControl.State?
    private var streams: [ObjectIdentifier: NWConnection] = [:]
    private var heartbeat: DispatchSourceTimer?
    private var started: CheckedContinuation<UInt16?, Never>?
    /// Reports the number of connected devices (on any thread).
    public var devicesChanged: (@Sendable (Int) -> Void)?

    public init(pairing: RemoteControl.Pairing, command: @escaping CommandExecute) throws {
        let parameter = NWParameters.tcp
        parameter.allowLocalEndpointReuse = true
        listener = try NWListener(using: parameter)
        self.pairing = pairing
        self.command = command
    }

    /// Starts the server; returns the port, or `nil` if listening fails.
    public func start() async -> UInt16? {
        await withCheckedContinuation { (continuation: CheckedContinuation<UInt16?, Never>) in
            started = continuation
            listener.stateUpdateHandler = { [weak self] status in
                guard let self, let continuation = self.started else { return }
                switch status {
                case .ready: self.started = nil; continuation.resume(returning: self.listener.port?.rawValue)
                case .failed, .cancelled: self.started = nil; continuation.resume(returning: nil)
                default: break
                }
            }
            listener.newConnectionHandler = { [weak self] connection in self?.takeAn(connection) }
            listener.start(queue: queue)
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(deadline: .now() + 15, repeating: 15)
            timer.setEventHandler { [weak self] in self?.sendAnAll(RemoteControl.heartbeat) }
            timer.resume()
            heartbeat = timer
        }
    }

    /// New state of the talk: goes immediately to all connected devices.
    public func report(_ new: RemoteControl.State) {
        queue.async {
            guard new != self.state else { return }
            self.state = new
            self.sendAnAll(RemoteControl.event(new))
        }
    }

    public var devices: Int { queue.sync { streams.count } }

    public func end() {
        queue.async {
            self.heartbeat?.cancel()
            self.heartbeat = nil
            self.listener.cancel()
            self.streams.values.forEach { $0.cancel() }
            self.streams = [:]
            self.devicesChanged?(0)
        }
    }

    // MARK: Connections

    private func takeAn(_ connection: NWConnection) {
        connection.start(queue: queue)
        receive(connection, buffer: Data())
    }

    private func receive(_ connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16 * 1024) { [weak self] data, _, end, error in
            guard let self else { return }
            var buffer = buffer
            if let data { buffer.append(data) }
            switch HTTPRequest.read(buffer) {
            case .done(let request, _): self.edit(request, connection)
            case .invalid: self.reply(HTTPResponse(status: 400), connection)
            case .incomplete:
                if end || error != nil { connection.cancel() } else { self.receive(connection, buffer: buffer) }
            }
        }
    }

    private func edit(_ request: HTTPRequest, _ connection: NWConnection) {
        let text = { (s: String, type: String) in HTTPResponse(status: 200, type: type, content: Data(s.utf8)) }
        switch RemoteControl.route(request, pairing: &pairing) {
        case .page: reply(text(RemoteControl.page, "text/html; charset=utf-8"), connection)
        case .script: reply(text(RemoteControl.script, "text/javascript; charset=utf-8"), connection)
        case .style: reply(text(RemoteControl.style, "text/css; charset=utf-8"), connection)
        case .pair(let token):
            if let token {
                let json = (try? JSONSerialization.data(withJSONObject: ["token": token])) ?? Data()
                reply(HTTPResponse(status: 200, type: "application/json", content: json), connection)
            } else {
                reply(HTTPResponse(status: 403), connection)
            }
        case .locked: reply(HTTPResponse(status: 429), connection)
        case .state:
            if let state {
                reply(HTTPResponse(status: 200, type: "application/json", content: RemoteControl.json(state)), connection)
            } else {
                reply(HTTPResponse(status: 503), connection)
            }
        case .events: openStream(connection)
        case .command(.end):
            // Respond first, then end: when ending, the server closes all connections, including this one.
            reply(HTTPResponse(status: 204), connection, after: { [command] in command(.end) })
        case .command(let b):
            command(b)
            reply(HTTPResponse(status: 204), connection)
        case .forbidden: reply(HTTPResponse(status: 403), connection)
        case .notFound: reply(HTTPResponse(status: 404), connection)
        case .wrongMethod: reply(HTTPResponse(status: 405), connection)
        }
    }

    private func reply(_ response: HTTPResponse, _ connection: NWConnection, after: (@Sendable () -> Void)? = nil) {
        connection.send(content: response.data, contentContext: .finalMessage, isComplete: true,
                        completion: .contentProcessed { _ in
                            connection.cancel()
                            after?()
                        })
    }

    /// Server-Sent Events: head, then the current state immediately, then every change.
    private func openStream(_ connection: NWConnection) {
        let id = ObjectIdentifier(connection)
        streams[id] = connection
        devicesChanged?(streams.count)
        connection.stateUpdateHandler = { [weak self] status in
            switch status {
            case .failed, .cancelled:
                guard let self, self.streams.removeValue(forKey: id) != nil else { return }
                self.devicesChanged?(self.streams.count)
            default: break
            }
        }
        var start = HTTPResponse.eventStreamHeader
        if let state { start += RemoteControl.event(state) }
        connection.send(content: start, completion: .contentProcessed { _ in })
        // If the page disconnects, receiving ends; then the connection is closed.
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1024) { _, _, _, _ in connection.cancel() }
    }

    private func sendAnAll(_ data: Data) {
        for connection in streams.values {
            connection.send(content: data, completion: .contentProcessed { error in
                if error != nil { connection.cancel() }
            })
        }
    }
}
