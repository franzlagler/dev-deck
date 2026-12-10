import Foundation
import Testing
@testable import DevDeckCore

/// Führt Werkzeuge auf einem Test-Deck aus, wie es die App tun würde.
actor TestAusfuehrer: MCPWerkzeugAusfuehrer {
    var deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>Erste</h2>")])
    var werkzeuge = AgentWerkzeuge()
    var ausgewaehlt: Slide.ID? = "a"

    func rufe(_ name: String, _ eingabe: JSONWert) async -> WerkzeugErgebnis {
        werkzeuge.fuehreAus(name: name, eingabe: eingabe, deck: &deck, ausgewaehlteSlide: ausgewaehlt)
    }
}

@Suite("MCP-Server")
struct MCPServerTests {
    private func antwort(_ server: MCPServer, _ anfrage: String) async throws -> JSONWert? {
        try await server.verarbeite(zeile: anfrage).map { try JSONWert.lies($0) }
    }

    @Test func initialisierungNenntWerkzeugeUndAnweisungen() async throws {
        let server = MCPServer(ausfuehrer: TestAusfuehrer())
        let a = try await antwort(server, #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}"#)
        #expect(a?["id"]?.zahl == 1)
        #expect(a?["result"]?["protocolVersion"]?.text == "2025-06-18")
        #expect(a?["result"]?["capabilities"]?["tools"] != nil)
        #expect(a?["result"]?["serverInfo"]?["name"]?.text == "dev-deck")
        #expect(a?["result"]?["instructions"]?.text == AgentKontext.systemPrompt)
    }

    @Test func unbekannteProtokollversionBekommtUnsere() async throws {
        let server = MCPServer(ausfuehrer: TestAusfuehrer())
        let a = try await antwort(server, #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"1999-01-01"}}"#)
        #expect(a?["result"]?["protocolVersion"]?.text == MCPServer.bevorzugteVersion)
    }

    @Test func benachrichtigungenBekommenKeineAntwort() async throws {
        let server = MCPServer(ausfuehrer: TestAusfuehrer())
        #expect(try await antwort(server, #"{"jsonrpc":"2.0","method":"notifications/initialized"}"#) == nil)
    }

    @Test func ping() async throws {
        let server = MCPServer(ausfuehrer: TestAusfuehrer())
        let a = try await antwort(server, #"{"jsonrpc":"2.0","id":"p","method":"ping"}"#)
        #expect(a?["id"]?.text == "p")
        #expect(a?["result"] == [:])
    }

    @Test func werkzeuglisteImMCPFormat() async throws {
        let server = MCPServer(ausfuehrer: TestAusfuehrer())
        let a = try await antwort(server, #"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#)
        let werkzeuge = a?["result"]?["tools"]?.liste ?? []
        #expect(werkzeuge.count == AgentWerkzeuge.definitionen.count)
        let lesen = werkzeuge.first { $0["name"]?.text == "slide_lesen" }
        #expect(lesen?["inputSchema"]?["required"] == ["slide_id"])
        #expect(lesen?["input_schema"] == nil)
        #expect(lesen?["eager_input_streaming"] == nil)
    }

    @Test func werkzeugaufrufLiefertErgebnisAlsText() async throws {
        let ausfuehrer = TestAusfuehrer()
        let server = MCPServer(ausfuehrer: ausfuehrer)
        let a = try await antwort(server, #"{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"slide_anlegen","arguments":{"html":"<h2>Neu</h2>"}}}"#)
        #expect(a?["result"]?["isError"]?.bool == false)
        let text = a?["result"]?["content"]?.liste?.first?["text"]?.text ?? ""
        #expect(try JSONWert.lies(text)["slide_id"] != nil)
        #expect(await ausfuehrer.deck.slides.count == 2)
    }

    @Test func abgelehnterAufrufIstIsError() async throws {
        let server = MCPServer(ausfuehrer: TestAusfuehrer())
        let a = try await antwort(server, #"{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"slide_anlegen","arguments":{"html":"<p>ohne Titel</p>"}}}"#)
        #expect(a?["result"]?["isError"]?.bool == true)
    }

    @Test func unbekannteMethode() async throws {
        let server = MCPServer(ausfuehrer: TestAusfuehrer())
        let a = try await antwort(server, #"{"jsonrpc":"2.0","id":5,"method":"resources/list"}"#)
        #expect(a?["error"]?["code"]?.zahl == -32601)
    }

    @Test func kaputtesJSON() async throws {
        let server = MCPServer(ausfuehrer: TestAusfuehrer())
        let a = try await antwort(server, "{kaputt")
        #expect(a?["error"]?["code"]?.zahl == -32700)
        #expect(a?["id"] == .null)
    }

    @Test func aufrufOhneNameIstUngueltig() async throws {
        let server = MCPServer(ausfuehrer: TestAusfuehrer())
        let a = try await antwort(server, #"{"jsonrpc":"2.0","id":6,"method":"tools/call","params":{}}"#)
        #expect(a?["error"]?["code"]?.zahl == -32602)
    }
}

@Suite("Kontext-Werkzeug")
struct KontextWerkzeugTests {
    @Test func kontextLesenLiefertAuswahlUndBefunde() async throws {
        let ausfuehrer = TestAusfuehrer()
        let e = await ausfuehrer.rufe("kontext_lesen", [:])
        #expect(!e.istFehler)
        #expect(e.inhalt["ausgewaehlte_slide"]?["slide_id"]?.text == "a")
        #expect(e.inhalt["befunde"]?.liste != nil)
    }

    @Test func kontextLesenIstDefiniert() {
        #expect(AgentWerkzeuge.definitionen.contains { $0["name"]?.text == "kontext_lesen" })
        #expect(AgentKontext.systemPrompt.contains("kontext_lesen"))
    }
}

@Suite("Verbindung App ↔ Hilfsprogramm")
struct VerbindungsprotokollTests {
    @Test func anfrageHinUndZurueck() throws {
        let zeile = Verbindungsprotokoll.anfrage(werkzeug: "slide_lesen", eingabe: ["slide_id": "a"])
        #expect(!zeile.contains("\n"))
        let gelesen = try Verbindungsprotokoll.leseAnfrage(zeile)
        #expect(gelesen.werkzeug == "slide_lesen")
        #expect(gelesen.eingabe == ["slide_id": "a"])
    }

    @Test func antwortHinUndZurueck() throws {
        let ergebnis = WerkzeugErgebnis(inhalt: ["x": 1], istFehler: true, protokoll: "Folie 1 geändert")
        let zeile = Verbindungsprotokoll.antwort(ergebnis)
        #expect(!zeile.contains("\n"))
        #expect(try Verbindungsprotokoll.leseAntwort(zeile) == ergebnis)
    }
}
