import Foundation
import Testing
@testable import DevDeckCore

/// The server on the real network, addressed via 127.0.0.1 (ADR 0020).
@Suite("Remote control over the network", .serialized)
struct FernbedienungServerTests {
    final class Protokoll: @unchecked Sendable {
        private let sperre = NSLock()
        private var befehle: [Fernbedienung.Befehl] = []
        func merke(_ b: Fernbedienung.Befehl) { sperre.withLock { befehle.append(b) } }
        var alle: [Fernbedienung.Befehl] { sperre.withLock { befehle } }
    }

    private func zustand() -> Fernbedienung.Zustand {
        let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h1>Start</h1>", notizen: "Hallo"), Slide(id: "b", html: "<h1>B</h1>")])
        return Fernbedienung.Zustand(vortrag: Vortrag(deck: deck), beginn: .now, zielzeitMinuten: 0)
    }

    private func starte(_ protokoll: Protokoll) async throws -> (FernbedienungServer, UInt16) {
        let server = try FernbedienungServer(kopplung: Fernbedienung.Kopplung(token: String(repeating: "b", count: 32), pin: "4829"),
                                             befehl: { protokoll.merke($0) })
        let port = try #require(await server.starte())
        server.melde(zustand())
        return (server, port)
    }

    private func abruf(_ port: UInt16, _ pfad: String, methode: String = "GET", koerper: String? = nil) async throws -> (Int, Data) {
        var anfrage = URLRequest(url: URL(string: "http://127.0.0.1:\(port)\(pfad)")!)
        anfrage.httpMethod = methode
        anfrage.httpBody = koerper.map { Data($0.utf8) }
        anfrage.timeoutInterval = 5
        let (daten, antwort) = try await URLSession.shared.data(for: anfrage)
        return ((antwort as! HTTPURLResponse).statusCode, daten)
    }

    @Test func seiteKoppelnUndSteuern() async throws {
        let protokoll = Protokoll()
        let (server, port) = try await starte(protokoll)
        defer { server.beende() }

        let (status, seite) = try await abruf(port, "/")
        #expect(status == 200)
        #expect(String(decoding: seite, as: UTF8.self).contains(#"<input id="pin""#))

        #expect(try await abruf(port, "/zustand").0 == 403)
        #expect(try await abruf(port, "/koppeln", methode: "POST", koerper: "pin=0000").0 == 403)
        let (ok, json) = try await abruf(port, "/koppeln", methode: "POST", koerper: "pin=4829")
        #expect(ok == 200)
        let token = try #require(try JSONSerialization.jsonObject(with: json) as? [String: String])["token"]
        #expect(token == String(repeating: "b", count: 32))

        let (zStatus, zDaten) = try await abruf(port, "/zustand?t=\(token!)")
        #expect(zStatus == 200)
        #expect(try JSONDecoder().decode(Fernbedienung.Zustand.self, from: zDaten).anzahl == 2)

        #expect(try await abruf(port, "/befehl?t=\(token!)&b=weiter", methode: "POST").0 == 204)
        #expect(protokoll.alle == [.weiter])
    }

    @Test func ereignisstromLiefertDenZustand() async throws {
        let (server, port) = try await starte(Protokoll())
        defer { server.beende() }
        let url = URL(string: "http://127.0.0.1:\(port)/ereignisse?t=\(String(repeating: "b", count: 32))")!
        let (bytes, antwort) = try await URLSession.shared.bytes(from: url)
        #expect((antwort as! HTTPURLResponse).value(forHTTPHeaderField: "Content-Type") == "text/event-stream")
        var zeilen = bytes.lines.makeAsyncIterator()
        let erste = try await zeilen.next()
        #expect(erste?.hasPrefix("data: {") == true)
        #expect(server.geraete == 1)
    }
}
