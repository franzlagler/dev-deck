import Foundation
import Testing
@testable import DevDeckCore

@Suite("Lokale Verbindung", .serialized)
struct SocketTests {
    private func server(_ edit: @escaping SocketServer.Editor) throws -> (SocketServer, ConnectionData) {
        let secret = ConnectionData.newSecret()
        let server = try SocketServer(secret: secret, edit: edit)
        return (server, ConnectionData(port: server.port, secret: secret))
    }

    @Test func requestAndResponse() throws {
        let (server, data) = try server { "echo:" + $0 }
        defer { server.end() }
        let client = SocketClient { data }
        #expect(try client.send("hallo") == "echo:hallo")
        #expect(try client.send("two") == "echo:zwei")
    }

    @Test func wrongSecretIsRejected() throws {
        let (server, data) = try server { $0 }
        defer { server.end() }
        let client = SocketClient { ConnectionData(port: data.port, secret: "falsch") }
        #expect(throws: SocketError.rejected) { try client.send("x") }
    }

    @Test func longLinesWithUmlauts() throws {
        let (server, data) = try server { $0 }
        defer { server.end() }
        let long = String(repeating: "Größe ", count: 50_000)
        #expect(try SocketClient { data }.send(long) == long)
    }

    @Test func withoutConnectionDataGoesUnderstandableError() {
        #expect(throws: SocketError.noConnection) { try SocketClient { nil }.send("x") }
    }

    @Test func withoutServerGoesUnderstandableError() throws {
        let (server, data) = try server { $0 }
        server.end()
        #expect(throws: SocketError.noConnection) { try SocketClient { data }.send("x") }
    }

    @Test func multipleClientsSimultaneously() async throws {
        let (server, data) = try server { "ok:" + $0 }
        defer { server.end() }
        try await withThrowingTaskGroup(of: String.self) { group in
            for i in 0..<5 {
                group.addTask { try SocketClient { data }.send("\(i)") }
            }
            var responses: Set<String> = []
            for try await a in group { responses.insert(a) }
            #expect(responses == Set((0..<5).map { "ok:\($0)" }))
        }
    }

    @Test func connectionFileIsOnlyForTheUser() throws {
        let path = NSTemporaryDirectory() + "verbindung-\(UUID().uuidString).json"
        defer { try? FileManager.default.removeItem(atPath: path) }
        let data = ConnectionData(port: 4711, secret: "abc")
        try data.write(by: path)
        #expect(ConnectionData.read(from: path) == data)
        let permissions = try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int
        #expect(permissions == 0o600)
    }

    @Test func secretsAreRandom() {
        let a = ConnectionData.newSecret(), b = ConnectionData.newSecret()
        #expect(a != b)
        #expect(a.count == 64)
    }
}
