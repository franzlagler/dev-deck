import Foundation
import Testing
@testable import DevDeckCore

/// Welches Programm spricht mit der App? Das Hilfsprogramm gibt den Namen weiter, den Claude beim Start mitsendet (ADR 0059).
@Suite("Agent-Programme")
struct AgentProgrammTests {
    @Test func erkenntClaudeCodeUndDesktop() {
        #expect(AgentProgramm(clientName: "claude-code") == .claudeCode)
        #expect(AgentProgramm(clientName: "Claude Code") == .claudeCode)
        #expect(AgentProgramm(clientName: "claude-ai") == .claudeDesktop)
        #expect(AgentProgramm(clientName: "Claude Desktop") == .claudeDesktop)
        #expect(AgentProgramm(clientName: "irgendwas") == nil)
        #expect(AgentProgramm(clientName: nil) == nil)
    }

    @Test func anfrageTraegtDenProgrammnamen() throws {
        let zeile = Verbindungsprotokoll.anfrage(werkzeug: "slide_lesen", eingabe: [:], client: "claude-code")
        #expect(try Verbindungsprotokoll.leseAnfrage(zeile).client == "claude-code")
        let ohne = Verbindungsprotokoll.anfrage(werkzeug: "slide_lesen", eingabe: [:])
        #expect(try Verbindungsprotokoll.leseAnfrage(ohne).client == nil)
    }

    @Test func serverMeldetDenClientBeimStart() async {
        let ausfuehrer = ClientMerker()
        let server = MCPServer(ausfuehrer: ausfuehrer)
        _ = await server.verarbeite(zeile: #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","clientInfo":{"name":"claude-code","version":"1"}}}"#)
        #expect(ausfuehrer.name == "claude-code")
    }

    @Test func statusJeProgramm() {
        let jetzt = Date(timeIntervalSince1970: 1_000)
        var s = AgentProgrammStand()
        #expect(s.gesehen(.claudeCode) == nil)
        s.sah(.claudeCode, am: jetzt)
        #expect(s.gesehen(.claudeCode) == jetzt)
        #expect(s.gesehen(.claudeDesktop) == nil)
        #expect(s.verbundeneProgramme == [.claudeCode])
        s.sah(.claudeDesktop, am: jetzt)
        #expect(s.verbundeneProgramme == [.claudeCode, .claudeDesktop])
    }

    /// Die Einrichtung erkennt die App selbst: Claude Code und Claude Desktop tragen Dev Deck unter „mcpServers“ ein.
    @Test func eintragInDerKonfigurationWirdErkannt() {
        let mit = Data(#"{"numStartups":3,"mcpServers":{"dev-deck":{"type":"stdio","command":"/x/devdeck-mcp"}}}"#.utf8)
        let ohne = Data(#"{"mcpServers":{"anderer":{"command":"y"}}}"#.utf8)
        #expect(ClaudeDesktopKonfiguration.hatEintrag(in: mit))
        #expect(!ClaudeDesktopKonfiguration.hatEintrag(in: ohne))
        #expect(!ClaudeDesktopKonfiguration.hatEintrag(in: Data("kein json".utf8)))
    }

    @Test func standUeberlebtSpeichern() throws {
        var s = AgentProgrammStand()
        s.sah(.claudeCode, am: Date(timeIntervalSince1970: 5))
        let neu = try AgentProgrammStand(daten: s.daten)
        #expect(neu == s)
    }
}

final class ClientMerker: MCPWerkzeugAusfuehrer, @unchecked Sendable {
    nonisolated(unsafe) var name: String?
    func rufe(_ name: String, _ eingabe: JSONWert) async -> WerkzeugErgebnis { .fehler("x", "x") }
    func meldeClient(_ name: String) { self.name = name }
}
