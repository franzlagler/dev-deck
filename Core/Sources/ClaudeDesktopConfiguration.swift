import Foundation

/// The entry for Dev Deck in `claude_desktop_config.json` under “mcpServers”. The file belongs to Claude Desktop and other
/// servers: everything else stays as it is; what cannot be read is never overwritten.
public enum ClaudeDesktopConfiguration {
    public static let name = "dev-deck"

    public struct Failure: Error, Equatable, Sendable { public let message: String }

    /// The file with the entry. `nil` or empty counts as a new file.
    public static func withEntry(in data: Data?, command: String) throws -> Data {
        var root = try read(data)
        var server = root["mcpServers"] as? [String: Any] ?? [:]
        server[name] = ["command": command]
        root["mcpServers"] = server
        return try write(root)
    }

    /// The file without the Dev Deck entry.
    public static func withoutEntry(in data: Data) throws -> Data {
        var root = try read(data)
        var server = root["mcpServers"] as? [String: Any] ?? [:]
        server[name] = nil
        root["mcpServers"] = server.isEmpty ? nil : server
        return try write(root)
    }

    public static func hasEntry(in data: Data) -> Bool {
        ((try? read(data))?["mcpServers"] as? [String: Any])?[name] != nil
    }

    private static func read(_ data: Data?) throws -> [String: Any] {
        guard let data, !data.isEmpty else { return [:] }
        guard let object = try? JSONSerialization.jsonObject(with: data), let root = object as? [String: Any] else {
            throw Failure(message: "Die Konfiguration von Claude Desktop ist kein gültiges JSON-Objekt. Dev Deck ändert sie nicht.")
        }
        return root
    }

    private static func write(_ root: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }
}
