import Foundation

/// Wo die Einrichtung des Agents steht – der Statuskopf in Einstellungen ▸ Agent (ADR 0059).
public enum AgentEinrichtung {
    /// Zustand der Kopie des Hilfsprogramms, wie die App ihn kennt.
    public enum Helfer: Sendable { case fehlt, veraltet, gesperrt, bereit }

    public enum Status: Equatable, Sendable {
        case hilfsprogrammFehlt, gesperrt, anbindungLaeuftNicht, bereitZumVerbinden, verbunden

        /// Wie viele Schritte die Einrichtung hat: Mit der Sperre kommt „Freigeben“ dazu.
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
    /// Ein Halbsatz, was Claude mit dieser Stufe tun kann.
    public var erklaerung: String {
        switch self {
        case .lesen: Lokalisierung.anzeige("Folien ansehen")
        case .bearbeiten: Lokalisierung.anzeige("Folien ändern und anlegen")
        case .loeschen: Lokalisierung.anzeige("Folien ändern, anlegen und löschen")
        }
    }
}
