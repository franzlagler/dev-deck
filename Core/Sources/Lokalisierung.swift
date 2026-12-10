import Foundation

/// Sprache der Meldungen und Namen aus der Fachlogik, die in der Oberfläche erscheinen (ADR 0013).
/// Standard ist Deutsch, die Ausgangssprache; die App setzt beim Start ihre Sprache.
/// Texte im Deck selbst folgen dagegen der Sprache des Decks (`Decktexte`).
public enum Lokalisierung {
    public static var sprache: String {
        get { ueberschrieben ?? gesetzt }
        set { gesetzt = newValue }
    }

    nonisolated(unsafe) private static var gesetzt = "de"
    /// Für Tests: Sprache nur innerhalb eines Tasks, ohne andere, parallel laufende Tests zu stören.
    @TaskLocal static var ueberschrieben: String?

    /// Text in der gewählten Sprache; ohne Übersetzung bleibt der deutsche Ausgangstext.
    static func text(_ wert: String.LocalizationValue, sprache: String = Lokalisierung.sprache) -> String {
        let code = String(sprache.prefix(2)).lowercased()
        guard code != "de", let pfad = Bundle.module.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: pfad) else {
            // Deutsch ist die Ausgangssprache: Eine Tabelle, die es nicht gibt, liefert den Ausgangstext.
            return String(localized: wert, table: "Ausgangstext", bundle: .module)
        }
        return String(localized: wert, bundle: bundle)
    }
}

extension Lokalisierung {
    /// Ein Name aus einer Tabelle der Fachlogik (Vorlage, Element, Gestaltungsoption …) in der App-Sprache.
    public static func anzeige(_ name: String) -> String {
        text(String.LocalizationValue(name))
    }
}

/// Kurzform für lokalisierte Texte der Fachlogik.
func L(_ wert: String.LocalizationValue) -> String {
    Lokalisierung.text(wert)
}
