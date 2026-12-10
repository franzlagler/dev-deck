import Foundation

/// Where the agent setup stands – the status header in Einstellungen ▸ Agent (ADR 0059).
public enum AgentEinrichtung {
    /// State of the helper program copy, as the app knows it.
    public enum Helfer: Sendable { case fehlt, veraltet, gesperrt, bereit }

    public enum Status: Equatable, Sendable {
        case hilfsprogrammFehlt, gesperrt, anbindungLaeuftNicht, bereitZumVerbinden, verbunden

        /// How many steps the setup has: with the lock, „Freigeben“ is added.
        public var schritte: Int { self == .gesperrt ? 3 : 2 }

        public var titel: String {
            switch self {
            case .hilfsprogrammFehlt: Lokalisierung.anzeige("Noch nicht eingerichtet")
            case .gesperrt: Lokalisierung.anzeige("Noch ein Schritt nötig")
            case .anbindungLaeuftNicht: Lokalisierung.anzeige("Die Verbindung startet nicht")
            case .bereitZumVerbinden: Lokalisierung.anzeige("Bereit für Claude")
            case .verbunden: Lokalisierung.anzeige("Claude ist verbunden")
            }
        }

        public var erklaerung: String {
            switch self {
            case .hilfsprogrammFehlt: Lokalisierung.anzeige("Installiere die Verbindung, damit Claude Dev Deck erreicht.")
            case .gesperrt: Lokalisierung.anzeige("macOS hält die Verbindung zurück.")
            case .anbindungLaeuftNicht: Lokalisierung.anzeige("Schalte „Agent verwenden“ aus und wieder ein.")
            case .bereitZumVerbinden: Lokalisierung.anzeige("Verbinde jetzt Claude Code oder Claude Desktop.")
            case .verbunden: Lokalisierung.anzeige("Claude kann dein vorderstes Deck lesen und bearbeiten.")
            }
        }
    }

    public static func status(helfer: Helfer, anbindungLaeuft: Bool, verbunden: Bool) -> Status {
        switch helfer {
        case .fehlt, .veraltet: .hilfsprogrammFehlt
        case .gesperrt: .gesperrt
        case .bereit:
            if !anbindungLaeuft { .anbindungLaeuftNicht } else { verbunden ? .verbunden : .bereitZumVerbinden }
        }
    }
}

extension AgentRechte {
    /// A short clause on what Claude can do with this level.
    public var erklaerung: String {
        switch self {
        case .lesen: Lokalisierung.anzeige("Folien ansehen")
        case .bearbeiten: Lokalisierung.anzeige("Folien ändern und anlegen")
        case .loeschen: Lokalisierung.anzeige("Folien ändern, anlegen und löschen")
        }
    }
}
