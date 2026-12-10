import Foundation
import Testing
@testable import DevDeckCore

/// Runs tools on a test deck, as the app would.
actor TestRunner: MCPToolRunner {
    var deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>Erste</h2>")])
    var tools = AgentTools()
    var selected: Slide.ID? = "a"

    func call(_ name: String, _ input: JSONValue) async -> ToolResult {
        tools.runFrom(name: name, input: input, deck: &deck, selectedSlide: selected)
    }
}

@Suite("mcp-server")
struct MCPServerTests {
    private func response(_ server: MCPServer, _ request: String) async throws -> JSONValue? {
        try await server.process(line: request).map { try JSONValue.read($0) }
    }

    @Test func initializationNamesToolsAndInstructions() async throws {
        let server = MCPServer(runner: TestRunner())
        let a = try await response(server, #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}"#)
        #expect(a?["id"]?.number == 1)
        #expect(a?["result"]?["protocolVersion"]?.text == "2025-06-18")
        #expect(a?["result"]?["capabilities"]?["tools"] != nil)
        #expect(a?["result"]?["serverInfo"]?["name"]?.text == "dev-deck")
        #expect(a?["result"]?["instructions"]?.text == AgentContext.systemPrompt)
    }

    @Test func unknownProtocolVersionGetsOur() async throws {
        let server = MCPServer(runner: TestRunner())
        let a = try await response(server, #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"1999-01-01"}}"#)
        #expect(a?["result"]?["protocolVersion"]?.text == MCPServer.preferredVersion)
    }

    @Test func notificationsGetNoResponse() async throws {
        let server = MCPServer(runner: TestRunner())
        #expect(try await response(server, #"{"jsonrpc":"2.0","method":"notifications/initialized"}"#) == nil)
    }

    @Test func ping() async throws {
        let server = MCPServer(runner: TestRunner())
        let a = try await response(server, #"{"jsonrpc":"2.0","id":"p","method":"ping"}"#)
        #expect(a?["id"]?.text == "p")
        #expect(a?["result"] == [:])
    }

    @Test func toolListInMCPFormat() async throws {
        let server = MCPServer(runner: TestRunner())
        let a = try await response(server, #"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#)
        let tools = a?["result"]?["tools"]?.list ?? []
        #expect(tools.count == AgentTools.definitions.count)
        let read = tools.first { $0["name"]?.text == "slide_read" }
        #expect(read?["inputSchema"]?["required"] == ["slide_id"])
        #expect(read?["input_schema"] == nil)
        #expect(read?["eager_input_streaming"] == nil)
    }

    @Test func toolCallReturnsResultAsText() async throws {
        let runner = TestRunner()
        let server = MCPServer(runner: runner)
        let a = try await response(server, #"{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"slide_anlegen","arguments":{"html":"<h2>Neu</h2>"}}}"#)
        #expect(a?["result"]?["isError"]?.bool == false)
        let text = a?["result"]?["content"]?.list?.first?["text"]?.text ?? ""
        #expect(try JSONValue.read(text)["slide_id"] != nil)
        #expect(await runner.deck.slides.count == 2)
    }

    @Test func rejectedCallIsIsError() async throws {
        let server = MCPServer(runner: TestRunner())
        let a = try await response(server, #"{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"slide_anlegen","arguments":{"html":"<p>ohne Titel</p>"}}}"#)
        #expect(a?["result"]?["isError"]?.bool == true)
    }

    @Test func unknownMethod() async throws {
        let server = MCPServer(runner: TestRunner())
        let a = try await response(server, #"{"jsonrpc":"2.0","id":5,"method":"resources/list"}"#)
        #expect(a?["error"]?["code"]?.number == -32601)
    }

    @Test func brokenJSON() async throws {
        let server = MCPServer(runner: TestRunner())
        let a = try await response(server, "{kaputt")
        #expect(a?["error"]?["code"]?.number == -32700)
        #expect(a?["id"] == .null)
    }

    @Test func callWithoutNameIsInvalid() async throws {
        let server = MCPServer(runner: TestRunner())
        let a = try await response(server, #"{"jsonrpc":"2.0","id":6,"method":"tools/call","params":{}}"#)
        #expect(a?["error"]?["code"]?.number == -32602)
    }
}

@Suite("context-tool")
struct ContextToolTests {
    @Test func contextReadReturnsSelectionAndFindings() async throws {
        let runner = TestRunner()
        let e = await runner.call("context_read", [:])
        #expect(!e.isError)
        #expect(e.content["selected_slide"]?["slide_id"]?.text == "a")
        #expect(e.content["findings"]?.list != nil)
    }

    @Test func contextReadIsDefined() {
        #expect(AgentTools.definitions.contains { $0["name"]?.text == "context_read" })
        #expect(AgentContext.systemPrompt.contains("context_read"))
    }
}

@Suite("Verbindung App ↔ Hilfsprogramm")
struct ConnectionLogTests {
    @Test func requestForthAndBack() throws {
        let line = ConnectionLog.request(tool: "slide_read", input: ["slide_id": "a"])
        #expect(!line.contains("\n"))
        let read = try ConnectionLog.readRequest(line)
        #expect(read.tool == "slide_read")
        #expect(read.input == ["slide_id": "a"])
    }

    @Test func responseForthAndBack() throws {
        let result = ToolResult(content: ["x": 1], isError: true, logger: "Folie 1 geändert")
        let line = ConnectionLog.response(result)
        #expect(!line.contains("\n"))
        #expect(try ConnectionLog.readResponse(line) == result)
    }
}
