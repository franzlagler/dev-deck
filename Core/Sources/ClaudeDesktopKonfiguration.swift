import Foundation

/// The entry for Dev Deck in `claude_desktop_config.json` under „mcpServers“. The file belongs to Claude Desktop and other
/// servers: everything else stays as it is; what cannot be read is never overwritten.
public enum ClaudeDesktopKonfiguration {
    public static let name = "dev-deck"

    public struct Fehler: Error, Equatable, Sendable { public let meldung: String }

    /// The file with the entry. `nil` or empty counts as a new file.
    public static func mitEintrag(in daten: Data?, befehl: String) throws -> Data {
        var wurzel = try lies(daten)
        var server = wurzel["mcpServers"] as? [String: Any] ?? [:]
        server[name] = ["command": befehl]
        wurzel["mcpServers"] = server
        return try schreibe(wurzel)
    }

    /// The file without the Dev Deck entry.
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
