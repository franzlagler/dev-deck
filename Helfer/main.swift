// devdeck-mcp – MCP-Server für Claude Desktop und Claude Code (ADR 0005).
//
// Spricht MCP über stdio (eine JSON-RPC-Nachricht pro Zeile) und reicht jeden Werkzeugaufruf
// über die lokale Verbindung (127.0.0.1, Port und Geheimnis aus ~/.devdeck/verbindung.json)
// an die laufende Dev-Deck-App weiter. stdout gehört ausschließlich
// dem Protokoll; Meldungen gehen nach stderr.

import DevDeckCore
import Foundation

/// Echtes Benutzerverzeichnis (nicht das eines Sandbox-Containers).
func heimverzeichnis() -> String {
    if let eintrag = getpwuid(getuid()), let pfad = eintrag.pointee.pw_dir {
        return String(cString: pfad)
    }
    return NSHomeDirectory()
}

func melde(_ text: String) {
    FileHandle.standardError.write(Data("devdeck-mcp: \(text)\n".utf8))
}

/// Führt Werkzeugaufrufe in der App aus; startet sie bei Bedarf.
/// Die Hauptschleife unten bearbeitet Anfragen strikt nacheinander, daher ohne Sperre.
final class AppAusfuehrer: MCPWerkzeugAusfuehrer, @unchecked Sendable {
    private let client = SocketClient {
        Verbindungsdaten.lies(aus: Verbindungsprotokoll.verbindungsdatei(heim: heimverzeichnis()))
    }

    /// Der Name des Programms, das uns gestartet hat; die Hauptschleife setzt ihn vor allen Werkzeugaufrufen.
    nonisolated(unsafe) private var clientName: String?

    func meldeClient(_ name: String) { clientName = name }

    func rufe(_ name: String, _ eingabe: JSONWert) async -> WerkzeugErgebnis {
        let anfrage = Verbindungsprotokoll.anfrage(werkzeug: name, eingabe: eingabe, client: clientName)
        do {
            return try Verbindungsprotokoll.leseAntwort(try sendeMitStart(anfrage))
        } catch {
            melde("Werkzeugaufruf fehlgeschlagen: \(error)")
            return .fehler("app_nicht_erreichbar",
                           "Dev Deck läuft nicht oder ist nicht erreichbar. Bitte den Nutzer, Dev Deck zu öffnen und ein Deck zu laden.")
        }
    }

    private func sendeMitStart(_ anfrage: String) throws -> String {
        do {
            return try client.sende(anfrage)
        } catch SocketFehler.keineVerbindung {
            melde("App nicht erreichbar – starte Dev Deck")
            starteApp()
            for _ in 0..<20 {
                Thread.sleep(forTimeInterval: 0.5)
                if let antwort = try? client.sende(anfrage) { return antwort }
            }
            throw SocketFehler.keineVerbindung
        }
    }

    /// Öffnet die App, in deren Bundle dieses Hilfsprogramm liegt (…/DevDeck.app/Contents/MacOS/).
    private func starteApp() {
        let programm = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        let bundle = programm.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let prozess = Process()
        prozess.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        prozess.arguments = bundle.pathExtension == "app" ? ["-g", bundle.path] : ["-g", "-b", "com.example.devdeck"]
        try? prozess.run()
        prozess.waitUntilExit()
    }
}

let server = MCPServer(ausfuehrer: AppAusfuehrer())
setvbuf(stdout, nil, _IOLBF, 0)

while let zeile = readLine(strippingNewline: true) {
    guard !zeile.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
    let semaphor = DispatchSemaphore(value: 0)
    nonisolated(unsafe) var antwort: String?
    // Detached: Top-Level-Code läuft auf dem Main Actor; ein normaler Task würde dort auf den
    // blockierten Main-Thread warten (Deadlock).
    Task.detached {
        antwort = await server.verarbeite(zeile: zeile)
        semaphor.signal()
    }
    semaphor.wait()
    if let antwort {
        print(antwort)
        fflush(stdout)
    }
}
