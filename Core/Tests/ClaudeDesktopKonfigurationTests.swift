import Foundation
import Testing
@testable import DevDeckCore

/// Der Eintrag für Dev Deck in `claude_desktop_config.json`: andere Einträge und Einstellungen bleiben unberührt.
@Suite("Konfiguration von Claude Desktop")
struct ClaudeDesktopKonfigurationTests {
    private func json(_ daten: Data) throws -> [String: Any] { try #require(JSONSerialization.jsonObject(with: daten) as? [String: Any]) }
    private let befehl = "/Users/jemand/.devdeck/devdeck-mcp"

    @Test func neueDateiBekommtDenEintrag() throws {
        let ergebnis = try json(ClaudeDesktopKonfiguration.mitEintrag(in: nil, befehl: befehl))
        let server = try #require((ergebnis["mcpServers"] as? [String: Any])?["dev-deck"] as? [String: Any])
        #expect(server["command"] as? String == befehl)
    }

    @Test func leereDateiGiltAlsNeu() throws {
        let ergebnis = try json(ClaudeDesktopKonfiguration.mitEintrag(in: Data(), befehl: befehl))
        #expect((ergebnis["mcpServers"] as? [String: Any])?["dev-deck"] != nil)
    }

    @Test func andereEintraegeBleiben() throws {
        let alt = Data(#"{"theme":"dark","mcpServers":{"andere":{"command":"/bin/x","args":["a"]}}}"#.utf8)
        let ergebnis = try json(ClaudeDesktopKonfiguration.mitEintrag(in: alt, befehl: befehl))
        #expect(ergebnis["theme"] as? String == "dark")
        let server = try #require(ergebnis["mcpServers"] as? [String: Any])
        #expect((server["andere"] as? [String: Any])?["command"] as? String == "/bin/x")
        #expect(server["dev-deck"] != nil)
    }

    @Test func einVorhandenerEintragWirdErsetzt() throws {
        let alt = Data(#"{"mcpServers":{"dev-deck":{"command":"/alt"}}}"#.utf8)
        let neu = try ClaudeDesktopKonfiguration.mitEintrag(in: alt, befehl: befehl)
        let server = try #require((try json(neu)["mcpServers"] as? [String: Any])?["dev-deck"] as? [String: Any])
        #expect(server["command"] as? String == befehl)
    }

    @Test func ungueltigesJSONWirdNichtUeberschrieben() {
        #expect(throws: (any Error).self) { try ClaudeDesktopKonfiguration.mitEintrag(in: Data("{ kaputt".utf8), befehl: befehl) }
        #expect(throws: (any Error).self) { try ClaudeDesktopKonfiguration.mitEintrag(in: Data("[1,2]".utf8), befehl: befehl) }
    }

    @Test func eintragErkennenUndEntfernen() throws {
        let mit = try ClaudeDesktopKonfiguration.mitEintrag(in: Data(#"{"mcpServers":{"andere":{"command":"/x"}}}"#.utf8), befehl: befehl)
        #expect(ClaudeDesktopKonfiguration.hatEintrag(in: mit) && !ClaudeDesktopKonfiguration.hatEintrag(in: Data("{}".utf8)))
        let ohne = try ClaudeDesktopKonfiguration.ohneEintrag(in: mit)
        #expect(!ClaudeDesktopKonfiguration.hatEintrag(in: ohne))
        #expect((try json(ohne)["mcpServers"] as? [String: Any])?["andere"] != nil)
    }
}
