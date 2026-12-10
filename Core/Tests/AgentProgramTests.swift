import Foundation
import Testing
@testable import DevDeckCore

/// Which program talks to the app? The helper program passes on the name that Claude sends at startup (ADR 0059).
@Suite("Agent programs")
struct AgentProgramTests {
    @Test func detectsClaudeCodeAndDesktop() {
        #expect(AgentProgram(clientName: "claude-code") == .claudeCode)
        #expect(AgentProgram(clientName: "Claude Code") == .claudeCode)
        #expect(AgentProgram(clientName: "claude-ai") == .claudeDesktop)
        #expect(AgentProgram(clientName: "Claude Desktop") == .claudeDesktop)
        #expect(AgentProgram(clientName: "irgendwas") == nil)
        #expect(AgentProgram(clientName: nil) == nil)
    }

    @Test func requestCarriesTheProgramName() throws {
        let line = ConnectionLog.request(tool: "slide_read", input: [:], client: "claude-code")
        #expect(try ConnectionLog.readRequest(line).client == "claude-code")
        let without = ConnectionLog.request(tool: "slide_read", input: [:])
        #expect(try ConnectionLog.readRequest(without).client == nil)
    }

    @Test func serverReportsTheClientOnStart() async {
        let runner = ClientMarker()
        let server = MCPServer(runner: runner)
        _ = await server.process(line: #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","clientInfo":{"name":"claude-code","version":"1"}}}"#)
        #expect(runner.name == "claude-code")
    }

    @Test func statusJeProgram() {
        let now = Date(timeIntervalSince1970: 1_000)
        var s = AgentProgramState()
        #expect(s.seen(.claudeCode) == nil)
        s.saw(.claudeCode, at: now)
        #expect(s.seen(.claudeCode) == now)
        #expect(s.seen(.claudeDesktop) == nil)
        #expect(s.connectedPrograms == [.claudeCode])
        s.saw(.claudeDesktop, at: now)
        #expect(s.connectedPrograms == [.claudeCode, .claudeDesktop])
    }

    /// The setup detects the app itself: Claude Code and Claude Desktop register Dev Deck under „mcpServers“.
    @Test func entryInTheConfigurationIsDetected() {
        let with = Data(#"{"numStartups":3,"mcpServers":{"dev-deck":{"type":"stdio","command":"/x/devdeck-mcp"}}}"#.utf8)
        let without = Data(#"{"mcpServers":{"anderer":{"command":"y"}}}"#.utf8)
        #expect(ClaudeDesktopConfiguration.hasEntry(in: with))
        #expect(!ClaudeDesktopConfiguration.hasEntry(in: without))
        #expect(!ClaudeDesktopConfiguration.hasEntry(in: Data("kein json".utf8)))
    }

    @Test func stateSurvivesSave() throws {
        var s = AgentProgramState()
        s.saw(.claudeCode, at: Date(timeIntervalSince1970: 5))
        let new = try AgentProgramState(data: s.data)
        #expect(new == s)
    }
}

final class ClientMarker: MCPToolRunner, @unchecked Sendable {
    nonisolated(unsafe) var name: String?
    func call(_ name: String, _ input: JSONValue) async -> ToolResult { .error("x", "x") }
    func reportClient(_ name: String) { self.name = name }
}
