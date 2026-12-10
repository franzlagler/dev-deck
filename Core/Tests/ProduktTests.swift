import Foundation
import Testing
@testable import DevDeckCore

/// Name and subtitle of the app (ADR 0017).
@Suite("Produktname")
struct ProduktTests {
    @Test func nameUndUntertitel() {
        #expect(Produkt.name == "Dev Deck")
        #expect(Produkt.untertitel == "HTML slides. Accessibility first.")
    }

    @Test func mcpServerHeisstDevDeck() async throws {
        let server = MCPServer(ausfuehrer: TestAusfuehrer())
        let a = try await server.verarbeite(zeile: #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}"#).map { try JSONWert.lies($0) }
        #expect(a?["result"]?["serverInfo"]?["name"]?.text == "dev-deck")
        #expect(a?["result"]?["serverInfo"]?["title"]?.text == "Dev Deck")
    }

    @Test func verbindungImOrdnerDevDeck() {
        #expect(Verbindungsprotokoll.ordnerName == ".devdeck")
    }

    @Test func agentKenntDenNeuenNamen() {
        #expect(AgentKontext.systemPrompt.contains("Dev Deck"))
        #expect(!AgentKontext.systemPrompt.lowercased().contains("access deck") && !AgentKontext.systemPrompt.lowercased().contains("access-deck"))
        #expect(!AgentWerkzeuge.definitionen.description.contains("Access Deck"))
    }
}
