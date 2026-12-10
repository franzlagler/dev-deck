import Foundation
import Testing
@testable import DevDeckCore

/// The entry for Dev Deck in `claude_desktop_config.json`: other entries and settings remain untouched.
@Suite("Claude Desktop configuration")
struct ClaudeDesktopConfigurationTests {
    private func json(_ data: Data) throws -> [String: Any] { try #require(JSONSerialization.jsonObject(with: data) as? [String: Any]) }
    private let command = "/Users/jemand/.devdeck/devdeck-mcp"

    @Test func newFileGetsTheEntry() throws {
        let result = try json(ClaudeDesktopConfiguration.withEntry(in: nil, command: command))
        let server = try #require((result["mcpServers"] as? [String: Any])?["dev-deck"] as? [String: Any])
        #expect(server["command"] as? String == command)
    }

    @Test func emptyFileAppliesAsNew() throws {
        let result = try json(ClaudeDesktopConfiguration.withEntry(in: Data(), command: command))
        #expect((result["mcpServers"] as? [String: Any])?["dev-deck"] != nil)
    }

    @Test func otherEntriesRemain() throws {
        let alt = Data(#"{"theme":"dark","mcpServers":{"andere":{"command":"/bin/x","args":["a"]}}}"#.utf8)
        let result = try json(ClaudeDesktopConfiguration.withEntry(in: alt, command: command))
        #expect(result["theme"] as? String == "dark")
        let server = try #require(result["mcpServers"] as? [String: Any])
        #expect((server["other"] as? [String: Any])?["command"] as? String == "/bin/x")
        #expect(server["dev-deck"] != nil)
    }

    @Test func aExistingEntryIsReplaces() throws {
        let alt = Data(#"{"mcpServers":{"dev-deck":{"command":"/alt"}}}"#.utf8)
        let new = try ClaudeDesktopConfiguration.withEntry(in: alt, command: command)
        let server = try #require((try json(new)["mcpServers"] as? [String: Any])?["dev-deck"] as? [String: Any])
        #expect(server["command"] as? String == command)
    }

    @Test func invalidJSONIsNotOverwritten() {
        #expect(throws: (any Error).self) { try ClaudeDesktopConfiguration.withEntry(in: Data("{ kaputt".utf8), command: command) }
        #expect(throws: (any Error).self) { try ClaudeDesktopConfiguration.withEntry(in: Data("[1,2]".utf8), command: command) }
    }

    @Test func entryDetectAndRemove() throws {
        let with = try ClaudeDesktopConfiguration.withEntry(in: Data(#"{"mcpServers":{"andere":{"command":"/x"}}}"#.utf8), command: command)
        #expect(ClaudeDesktopConfiguration.hasEntry(in: with) && !ClaudeDesktopConfiguration.hasEntry(in: Data("{}".utf8)))
        let without = try ClaudeDesktopConfiguration.withoutEntry(in: with)
        #expect(!ClaudeDesktopConfiguration.hasEntry(in: without))
        #expect((try json(without)["mcpServers"] as? [String: Any])?["other"] != nil)
    }
}
