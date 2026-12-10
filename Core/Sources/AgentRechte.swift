import Foundation

/// Was der Agent in einem Deck darf (Einstellungen ▸ Agent): nur lesen, bearbeiten oder auch Folien löschen.
/// Die Stufen bauen aufeinander auf; Löschen ist standardmäßig aus.
public enum AgentRechte: String, CaseIterable, Comparable, Sendable {
    case lesen, bearbeiten, loeschen

    public static func < (a: Self, b: Self) -> Bool { a.rang < b.rang }
    private var rang: Int { switch self { case .lesen: 0; case .bearbeiten: 1; case .loeschen: 2 } }

    /// Name in der App-Sprache.
    public var name: String {
        switch self {
        case .lesen: Lokalisierung.anzeige("Nur lesen")
        case .bearbeiten: Lokalisierung.anzeige("Lesen und bearbeiten")
        case .loeschen: Lokalisierung.anzeige("Lesen, bearbeiten und Folien löschen")
        }
    }

    /// Die Stufe, die ein Werkzeug braucht; `nil` für ein unbekanntes Werkzeug.
    public static func benoetigt(werkzeug: String) -> AgentRechte? {
        switch werkzeug {
        case "kontext_lesen", "deck_ueberblick", "slide_lesen", "medien_auflisten", "theme_lesen", "regeln_lesen", "notizen_lesen":
            .lesen
        case "slide_anlegen", "slide_ersetzen", "slide_schreiben", "slides_anordnen", "sprache_setzen", "hintergrund_setzen",
             "folienart_setzen", "notizen_schreiben":
            .bearbeiten
        case "slide_loeschen":
            .loeschen
        default:
            nil
        }
    }

    /// Die Meldung an den Agenten, wenn eine Stufe fehlt: Er soll nicht weiterversuchen, sondern den Nutzer fragen.
    func meldung(fuer werkzeug: String, benoetigt: AgentRechte) -> String {
        switch benoetigt {
        case .loeschen:
            "Das Löschen von Folien ist in den Einstellungen von Dev Deck nicht erlaubt. Versuche es nicht erneut; sage dem Nutzer, dass er das Löschen unter Einstellungen ▸ Agent erlauben muss."
        default:
            "Das Bearbeiten ist in den Einstellungen von Dev Deck nicht erlaubt: Der Agent darf nur lesen. Versuche es nicht erneut; sage dem Nutzer, dass er das Bearbeiten unter Einstellungen ▸ Agent erlauben muss."
        }
    }
}
