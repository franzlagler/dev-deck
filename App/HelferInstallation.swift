import DevDeckCore
import Foundation

/// The helper program `devdeck-mcp` at a fixed location: `~/.devdeck/devdeck-mcp`. Claude Code and Claude Desktop launch it from
/// there, not from the app – so the connection does not break when the app is moved or updated, and the instructions
/// are correct on every Mac with its own user folder. The app keeps the copy up to date.
@MainActor
enum HelferInstallation {
    static let dateiName = "devdeck-mcp"

    static var ordner: String { "\(MCPAnbindung.heimverzeichnis())/\(Verbindungsprotokoll.ordnerName)" }
    /// The path the programs launch.
    static var ziel: String { "\(ordner)/\(dateiName)" }
    /// The path for display, with `~`.
    static var anzeigePfad: String { "~/\(Verbindungsprotokoll.ordnerName)/\(dateiName)" }
    private static var quelle: String { Bundle.main.bundleURL.appending(path: "Contents/MacOS/\(dateiName)").path }

    enum Zustand: Equatable {
        /// `gesperrt`: The copy carries the quarantine flag; macOS does not launch it (ADR 0058).
        case fehlt, veraltet, gesperrt, aktuell, ohneQuelle
    }

    static var zustand: Zustand {
        let fm = FileManager.default
        guard fm.fileExists(atPath: quelle) else { return .ohneQuelle }
        guard fm.isExecutableFile(atPath: ziel) else { return .fehlt }
        guard fm.contentsEqual(atPath: quelle, andPath: ziel) else { return .veraltet }
        return Quarantaene.traegtMarkierung(ziel) ? .gesperrt : .aktuell
    }

    /// Copies the helper program to the fixed location if it is missing or outdated.
    static func installiere() throws {
        guard zustand == .fehlt || zustand == .veraltet else { return }
        let fm = FileManager.default
        try fm.createDirectory(atPath: ordner, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        if fm.fileExists(atPath: ziel) { try fm.removeItem(atPath: ziel) }
        try fm.copyItem(atPath: quelle, toPath: ziel)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: ziel)
    }

    /// Deletes the folder and copies the helper program again.
    static func setzeZurueck() throws {
        try? FileManager.default.removeItem(atPath: ordner)
        try installiere()
    }

    /// The command that removes the quarantine flag.
    static var freigabeBefehl: String { Quarantaene.befehl(fuer: ziel) }

    /// The command for Claude Code, with this Mac's path.
    static var claudeCodeBefehl: String { #"claude mcp add --scope user dev-deck -- "\#(ziel)""# }
    /// The entry for Claude Desktop, to be pasted in by hand.
    static var claudeDesktopEintrag: String {
        """
        "dev-deck": {
          "command": "\(ziel)"
        }
        """
    }
}
