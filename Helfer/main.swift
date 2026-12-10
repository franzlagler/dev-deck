// devdeck-mcp – MCP server for Claude Desktop and Claude Code (ADR 0005).
//
// Speaks MCP over stdio (one JSON-RPC message per line) and forwards every tool call
// over the local connection (127.0.0.1, port and secret from ~/.devdeck/verbindung.json)
// to the running Dev Deck app. stdout belongs exclusively
// to the protocol; messages go to stderr.

import DevDeckCore
import Foundation

/// Real user directory (not that of a sandbox container).
func heimverzeichnis() -> String {
    if let eintrag = getpwuid(getuid()), let pfad = eintrag.pointee.pw_dir {
        return String(cString: pfad)
    }
    return NSHomeDirectory()
}

func melde(_ text: String) {
    FileHandle.standardError.write(Data("devdeck-mcp: \(text)\n".utf8))
}

/// Executes tool calls in the app; starts it if needed.
/// The main loop below processes requests strictly one after another, hence without a lock.
final class AppAusfuehrer: MCPWerkzeugAusfuehrer, @unchecked Sendable {
    private let client = SocketClient {
        Verbindungsdaten.lies(aus: Verbindungsprotokoll.verbindungsdatei(heim: heimverzeichnis()))
    }

    /// The name of the program that launched us; the main loop sets it before all tool calls.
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

    /// Opens the app in whose bundle this helper program lies (…/DevDeck.app/Contents/MacOS/).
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
    // Detached: Top-level code runs on the Main Actor; a normal Task would there wait for the
    // blocked main thread (deadlock).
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
