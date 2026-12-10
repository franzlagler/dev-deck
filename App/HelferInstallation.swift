import DevDeckCore
import Foundation

/// Das Hilfsprogramm `devdeck-mcp` an einem festen Ort: `~/.devdeck/devdeck-mcp`. Claude Code und Claude Desktop starten es von
/// dort, nicht aus der App – so bricht die Verbindung nicht, wenn die App verschoben oder aktualisiert wird, und die Anleitung
/// stimmt auf jedem Mac mit dem eigenen Benutzerordner. Die App hält die Kopie aktuell.
@MainActor
enum HelferInstallation {
    static let dateiName = "devdeck-mcp"

    static var ordner: String { "\(MCPAnbindung.heimverzeichnis())/\(Verbindungsprotokoll.ordnerName)" }
    /// Der Pfad, den die Programme starten.
    static var ziel: String { "\(ordner)/\(dateiName)" }
    /// Der Pfad für die Anzeige, mit `~`.
    static var anzeigePfad: String { "~/\(Verbindungsprotokoll.ordnerName)/\(dateiName)" }
    private static var quelle: String { Bundle.main.bundleURL.appending(path: "Contents/MacOS/\(dateiName)").path }

    enum Zustand: Equatable {
        /// `gesperrt`: Die Kopie trägt die Quarantäne-Markierung; macOS startet sie nicht (ADR 0058).
        case fehlt, veraltet, gesperrt, aktuell, ohneQuelle
    }

    static var zustand: Zustand {
        let fm = FileManager.default
        guard fm.fileExists(atPath: quelle) else { return .ohneQuelle }
        guard fm.isExecutableFile(atPath: ziel) else { return .fehlt }
        guard fm.contentsEqual(atPath: quelle, andPath: ziel) else { return .veraltet }
        return Quarantaene.traegtMarkierung(ziel) ? .gesperrt : .aktuell
    }

    /// Kopiert das Hilfsprogramm an den festen Ort, falls es fehlt oder veraltet ist.
    static func installiere() throws {
        guard zustand == .fehlt || zustand == .veraltet else { return }
        let fm = FileManager.default
        try fm.createDirectory(atPath: ordner, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        if fm.fileExists(atPath: ziel) { try fm.removeItem(atPath: ziel) }
        try fm.copyItem(atPath: quelle, toPath: ziel)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: ziel)
    }

    /// Löscht den Ordner und kopiert das Hilfsprogramm neu.
    static func setzeZurueck() throws {
        try? FileManager.default.removeItem(atPath: ordner)
        try installiere()
    }

    /// Der Befehl, der die Quarantäne-Markierung entfernt.
    static var freigabeBefehl: String { Quarantaene.befehl(fuer: ziel) }

    /// Der Befehl für Claude Code, mit dem Pfad dieses Macs.
    static var claudeCodeBefehl: String { #"claude mcp add --scope user dev-deck -- "\#(ziel)""# }
    /// Der Eintrag für Claude Desktop zum Einfügen von Hand.
    static var claudeDesktopEintrag: String {
        """
        "dev-deck": {
          "command": "\(ziel)"
        }
        """
    }
}
