import DevDeckCore
import Foundation
import Observation
import OSLog

private let protokoll = Logger(subsystem: "com.example.devdeck", category: "MCP")

/// Ein geöffnetes Deck-Fenster, auf das der Agent zugreifen kann.
@MainActor
final class DeckFenster {
    let id = UUID()
    var lesen: () -> Deck
    var schreiben: (Deck) -> Void
    var auswahl: () -> Slide.ID?
    /// Was der Agent in diesem Deck zuletzt gelesen hat (Grundlage für Schreibkonflikte).
    var werkzeuge = AgentWerkzeuge()
    /// Meldet dem Fenster jeden Werkzeugaufruf: Beschreibung und ob das Deck verändert wurde.
    var aktivitaet: (_ text: String, _ veraendert: Bool) -> Void = { _, _ in }

    init(lesen: @escaping () -> Deck, schreiben: @escaping (Deck) -> Void, auswahl: @escaping () -> Slide.ID?) {
        self.lesen = lesen
        self.schreiben = schreiben
        self.auswahl = auswahl
    }
}

/// Nimmt Werkzeugaufrufe von `devdeck-mcp` entgegen und führt sie auf dem aktiven Deck aus.
/// Läuft nur, wenn der Agent-Zugriff in den Einstellungen erlaubt ist.
@MainActor
@Observable
final class MCPAnbindung {
    static let shared = MCPAnbindung()

    @ObservationIgnored private var fenster: [UUID: DeckFenster] = [:]
    /// Zuletzt aktives Deck-Fenster – das aktive Deck für den Agent.
    @ObservationIgnored private var aktivesFenster: UUID?
    @ObservationIgnored private var server: SocketServer?
    /// Port der laufenden Verbindung; `nil`, wenn aus.
    private(set) var port: UInt16?

    func starte() {
        guard server == nil else { return }
        let heim = Self.heimverzeichnis()
        let ordner = "\(heim)/\(Verbindungsprotokoll.ordnerName)"
        do {
            try FileManager.default.createDirectory(atPath: ordner, withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
            let geheimnis = Verbindungsdaten.neuesGeheimnis()
            let neuerServer = try SocketServer(geheimnis: geheimnis) { zeile in
                await MCPAnbindung.bearbeite(zeile)
            }
            try Verbindungsdaten(port: neuerServer.port, geheimnis: geheimnis)
                .schreibe(nach: Verbindungsprotokoll.verbindungsdatei(heim: heim))
            server = neuerServer
            port = neuerServer.port
            protokoll.notice("MCP-Anbindung lauscht auf 127.0.0.1:\(neuerServer.port)")
        } catch {
            protokoll.error("MCP-Anbindung konnte nicht starten: \(String(describing: error), privacy: .public)")
        }
    }

    /// Beendet die Verbindung und löscht die Verbindungsdaten – ohne Erlaubnis kommt kein Agent heran.
    func stoppe() {
        server?.beende()
        server = nil
        port = nil
        try? FileManager.default.removeItem(atPath: Verbindungsprotokoll.verbindungsdatei(heim: Self.heimverzeichnis()))
        protokoll.notice("MCP-Anbindung beendet")
    }

    func melde(_ deck: DeckFenster) {
        fenster[deck.id] = deck
        if aktivesFenster == nil { aktivesFenster = deck.id }
    }

    func entferne(_ id: UUID) {
        fenster[id] = nil
        if aktivesFenster == id { aktivesFenster = fenster.keys.first }
    }

    func aktiviere(_ id: UUID) {
        if fenster[id] != nil { aktivesFenster = id }
    }

    private static func bearbeite(_ zeile: String) async -> String {
        guard let (werkzeug, eingabe, client) = try? Verbindungsprotokoll.leseAnfrage(zeile) else {
            return Verbindungsprotokoll.antwort(.fehler("ungueltige_anfrage", "Anfrage nicht lesbar."))
        }
        return await MainActor.run {
            Verbindungsprotokoll.antwort(shared.fuehreAus(werkzeug, eingabe, client: client))
        }
    }

    private func fuehreAus(_ werkzeug: String, _ eingabe: JSONWert, client: String?) -> WerkzeugErgebnis {
        Einstellung.merkeProgramm(AgentProgramm(clientName: client))
        guard let id = aktivesFenster, let deck = fenster[id] else {
            return .fehler("kein_deck", "In Dev Deck ist kein Deck geöffnet. Bitte den Nutzer, ein Deck zu öffnen oder anzulegen.")
        }
        var kopie = deck.lesen()
        let ergebnis = deck.werkzeuge.fuehreAus(name: werkzeug, eingabe: eingabe, deck: &kopie,
                                                ausgewaehlteSlide: deck.auswahl(), rechte: Einstellung.agentRechtestufe)
        let veraendert = kopie != deck.lesen()
        if veraendert { deck.schreiben(kopie) }
        deck.aktivitaet(ergebnis.protokoll ?? "liest das Deck", veraendert)
        if let zeile = ergebnis.protokoll {
            protokoll.notice("Agent: \(zeile, privacy: .public)")
        }
        return ergebnis
    }

    /// Echtes Benutzerverzeichnis; in der Sandbox liefert `NSHomeDirectory()` den Container.
    static func heimverzeichnis() -> String {
        if let eintrag = getpwuid(getuid()), let pfad = eintrag.pointee.pw_dir {
            return String(cString: pfad)
        }
        return NSHomeDirectory()
    }
}
