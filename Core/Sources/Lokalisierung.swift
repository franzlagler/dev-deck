import Foundation

/// Language of the messages and names from the domain logic that appear in the interface (ADR 0013).
/// The default is German, the source language; the app sets its language at startup.
/// Texts in the deck itself, by contrast, follow the language of the deck (`Decktexte`).
public enum Lokalisierung {
    public static var sprache: String {
        get { ueberschrieben ?? gesetzt }
        set { gesetzt = newValue }
    }

    nonisolated(unsafe) private static var gesetzt = "de"
    /// For tests: language only within a task, without disturbing other tests running in parallel.
    @TaskLocal static var ueberschrieben: String?

    /// Text in the chosen language; without a translation the German source text remains.
    static func text(_ wert: String.LocalizationValue, sprache: String = Lokalisierung.sprache) -> String {
        let code = String(sprache.prefix(2)).lowercased()
        guard code != "de", let pfad = Bundle.module.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: pfad) else {
            // German is the source language: a table that does not exist yields the source text.
            return String(localized: wert, table: "Ausgangstext", bundle: .module)
        }
        return String(localized: wert, bundle: bundle)
    }
}

extension Lokalisierung {
    /// A name from a table of the domain logic (Vorlage, element, Gestaltungsoption …) in the app language.
    public static func anzeige(_ name: String) -> String {
        text(String.LocalizationValue(name))
    }
}

/// Shorthand for localized texts of the domain logic.
func L(_ wert: String.LocalizationValue) -> String {
    Lokalisierung.text(wert)
}
