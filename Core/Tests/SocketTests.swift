import Foundation
import Testing
@testable import DevDeckCore

@Suite("Lokale Verbindung", .serialized)
struct SocketTests {
    private func server(_ bearbeite: @escaping SocketServer.Bearbeiter) throws -> (SocketServer, Verbindungsdaten) {
        let geheimnis = Verbindungsdaten.neuesGeheimnis()
        let server = try SocketServer(geheimnis: geheimnis, bearbeite: bearbeite)
        return (server, Verbindungsdaten(port: server.port, geheimnis: geheimnis))
    }

    @Test func anfrageUndAntwort() throws {
        let (server, daten) = try server { "echo:" + $0 }
        defer { server.beende() }
        let client = SocketClient { daten }
        #expect(try client.sende("hallo") == "echo:hallo")
        #expect(try client.sende("zwei") == "echo:zwei")
    }

    @Test func falschesGeheimnisWirdAbgewiesen() throws {
        let (server, daten) = try server { $0 }
        defer { server.beende() }
        let client = SocketClient { Verbindungsdaten(port: daten.port, geheimnis: "falsch") }
        #expect(throws: SocketFehler.abgewiesen) { try client.sende("x") }
    }

    @Test func langeZeilenMitUmlauten() throws {
        let (server, daten) = try server { $0 }
        defer { server.beende() }
        let lang = String(repeating: "Größe ", count: 50_000)
        #expect(try SocketClient { daten }.sende(lang) == lang)
    }

    @Test func ohneVerbindungsdatenKommtVerstaendlicherFehler() {
        #expect(throws: SocketFehler.keineVerbindung) { try SocketClient { nil }.sende("x") }
    }

    @Test func ohneServerKommtVerstaendlicherFehler() throws {
        let (server, daten) = try server { $0 }
        server.beende()
        #expect(throws: SocketFehler.keineVerbindung) { try SocketClient { daten }.sende("x") }
    }

    @Test func mehrereClientsGleichzeitig() async throws {
        let (server, daten) = try server { "ok:" + $0 }
        defer { server.beende() }
        try await withThrowingTaskGroup(of: String.self) { gruppe in
            for i in 0..<5 {
                gruppe.addTask { try SocketClient { daten }.sende("\(i)") }
            }
            var antworten: Set<String> = []
            for try await a in gruppe { antworten.insert(a) }
            #expect(antworten == Set((0..<5).map { "ok:\($0)" }))
        }
    }

    @Test func verbindungsdateiIstNurFuerDenBenutzer() throws {
        let pfad = NSTemporaryDirectory() + "verbindung-\(UUID().uuidString).json"
        defer { try? FileManager.default.removeItem(atPath: pfad) }
        let daten = Verbindungsdaten(port: 4711, geheimnis: "abc")
        try daten.schreibe(nach: pfad)
        #expect(Verbindungsdaten.lies(aus: pfad) == daten)
        let rechte = try FileManager.default.attributesOfItem(atPath: pfad)[.posixPermissions] as? Int
        #expect(rechte == 0o600)
    }

    @Test func geheimnisseSindZufaellig() {
        let a = Verbindungsdaten.neuesGeheimnis(), b = Verbindungsdaten.neuesGeheimnis()
        #expect(a != b)
        #expect(a.count == 64)
    }
}
