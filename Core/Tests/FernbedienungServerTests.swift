import Foundation
import Testing
@testable import DevDeckCore

/// The server on the real network, addressed via 127.0.0.1 (ADR 0020).
@Suite("Remote control over the network", .serialized)
struct RemoteControlServerTests {
    final class Logger: @unchecked Sendable {
        private let lock = NSLock()
        private var commands: [RemoteControl.Command] = []
        func remember(_ b: RemoteControl.Command) { lock.withLock { commands.append(b) } }
        var all: [RemoteControl.Command] { lock.withLock { commands } }
    }

    private func state() -> RemoteControl.State {
        let deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h1>Start</h1>", notes: "Hallo"), Slide(id: "b", html: "<h1>B</h1>")])
        return RemoteControl.State(talk: Talk(deck: deck), start: .now, targetTimeMinutes: 0)
    }

    private func start(_ logger: Logger) async throws -> (RemoteControlServer, UInt16) {
        let server = try RemoteControlServer(pairing: RemoteControl.Pairing(token: String(repeating: "b", count: 32), pin: "4829"),
                                             command: { logger.remember($0) })
        let port = try #require(await server.start())
        server.report(state())
        return (server, port)
    }

    private func fetch(_ port: UInt16, _ path: String, method: String = "GET", body: String? = nil) async throws -> (Int, Data) {
        var request = URLRequest(url: URL(string: "http://127.0.0.1:\(port)\(path)")!)
        request.httpMethod = method
        request.httpBody = body.map { Data($0.utf8) }
        request.timeoutInterval = 5
        let (data, response) = try await URLSession.shared.data(for: request)
        return ((response as! HTTPURLResponse).statusCode, data)
    }

    @Test func pagePairAndControl() async throws {
        let logger = Logger()
        let (server, port) = try await start(logger)
        defer { server.end() }

        let (status, page) = try await fetch(port, "/")
        #expect(status == 200)
        #expect(String(decoding: page, as: UTF8.self).contains(#"<input id="pin""#))

        #expect(try await fetch(port, "/zustand").0 == 403)
        #expect(try await fetch(port, "/koppeln", method: "POST", body: "pin=0000").0 == 403)
        let (ok, json) = try await fetch(port, "/koppeln", method: "POST", body: "pin=4829")
        #expect(ok == 200)
        let token = try #require(try JSONSerialization.jsonObject(with: json) as? [String: String])["token"]
        #expect(token == String(repeating: "b", count: 32))

        let (zStatus, zData) = try await fetch(port, "/zustand?t=\(token!)")
        #expect(zStatus == 200)
        #expect(try JSONDecoder().decode(RemoteControl.State.self, from: zData).count == 2)

        #expect(try await fetch(port, "/befehl?t=\(token!)&b=weiter", method: "POST").0 == 204)
        #expect(logger.all == [.next])
    }

    @Test func eventStreamReturnsTheState() async throws {
        let (server, port) = try await start(Logger())
        defer { server.end() }
        let url = URL(string: "http://127.0.0.1:\(port)/ereignisse?t=\(String(repeating: "b", count: 32))")!
        let (bytes, response) = try await URLSession.shared.bytes(from: url)
        #expect((response as! HTTPURLResponse).value(forHTTPHeaderField: "content-type") == "text/event-stream")
        var lines = bytes.lines.makeAsyncIterator()
        let first = try await lines.next()
        #expect(first?.hasPrefix("data: {") == true)
        #expect(server.devices == 1)
    }
}
