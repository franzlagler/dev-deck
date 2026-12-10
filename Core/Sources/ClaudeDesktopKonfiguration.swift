import Foundation

/// Der Eintrag für Dev Deck in `claude_desktop_config.json` unter „mcpServers“. Die Datei gehört Claude Desktop und anderen
/// Servern: Alles andere bleibt, wie es ist; was sich nicht lesen lässt, wird nie überschrieben.
public enum ClaudeDesktopKonfiguration {
    public static let name = "dev-deck"

    public struct Fehler: Error, Equatable, Sendable { public let meldung: String }

    /// Die Datei mit dem Eintrag. `nil` oder leer gilt als neue Datei.
    public static func mitEintrag(in daten: Data?, befehl: String) throws -> Data {
        var wurzel = try lies(daten)
        var server = wurzel["mcpServers"] as? [String: Any] ?? [:]
        server[name] = ["command": befehl]
        wurzel["mcpServers"] = server
        return try schreibe(wurzel)
    }

    /// Die Datei ohne den Eintrag von Dev Deck.
    public static func ohneEintrag(in daten: Data) throws -> Data {
        var wurzel = try lies(daten)
        var server = wurzel["mcpServers"] as? [String: Any] ?? [:]
        server[name] = nil
        wurzel["mcpServers"] = server.isEmpty ? nil : server
        return try schreibe(wurzel)
    }

    public static func hatEintrag(in daten: Data) -> Bool {
        ((try? lies(daten))?["mcpServers"] as? [String: Any])?[name] != nil
    }

    private static func lies(_ daten: Data?) throws -> [String: Any] {
        guard let daten, !daten.isEmpty else { return [:] }
        guard let objekt = try? JSONSerialization.jsonObject(with: daten), let wurzel = objekt as? [String: Any] else {
            throw Fehler(meldung: "Die Konfiguration von Claude Desktop ist kein gültiges JSON-Objekt. Dev Deck ändert sie nicht.")
        }
        return wurzel
    }

    private static func schreibe(_ wurzel: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: wurzel, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }
}
