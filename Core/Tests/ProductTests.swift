import Foundation
import Testing
@testable import DevDeckCore

/// Name and subtitle of the app (ADR 0017).
@Suite("Product name")
struct ProductTests {
    @Test func nameAndSubtitle() {
        #expect(Product.name == "Dev Deck")
        #expect(Product.subtitle == "HTML slides. Accessibility first.")
    }

    @Test func mcpServerIsCalledDevDeck() async throws {
        let server = MCPServer(runner: TestRunner())
        let a = try await server.process(line: #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}"#).map { try JSONValue.read($0) }
        #expect(a?["result"]?["serverInfo"]?["name"]?.text == "dev-deck")
        #expect(a?["result"]?["serverInfo"]?["title"]?.text == "Dev Deck")
    }

    @Test func connectionInFolderDevDeck() {
        #expect(ConnectionLog.folderName == ".devdeck")
    }

    @Test func agentKnowsTheNewNames() {
        #expect(AgentContext.systemPrompt.contains("Dev Deck"))
        #expect(!AgentContext.systemPrompt.lowercased().contains("access deck") && !AgentContext.systemPrompt.lowercased().contains("access-deck"))
        #expect(!AgentTools.definitions.description.contains("Access Deck"))
    }
}
