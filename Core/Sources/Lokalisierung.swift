import Foundation

/// Language of the messages and names from the domain logic that appear in the interface (ADR 0013).
/// The default is German, the source language; the app sets its language at startup.
/// Texts in the deck itself, by contrast, follow the language of the deck (`Decktexte`).
public enum Localization {
    public static var language: String {
        get { overwritten ?? set }
        set { set = newValue }
    }

    nonisolated(unsafe) private static var set = "de"
    /// For tests: language only within a task, without disturbing other tests running in parallel.
    @TaskLocal static var overwritten: String?

    /// Text in the chosen language; without a translation the German source text remains.
    static func text(_ value: String.LocalizationValue, language: String = Localization.language) -> String {
        let code = String(language.prefix(2)).lowercased()
        guard code != "de", let path = Bundle.module.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            // German is the source language: a table that does not exist yields the source text.
            return String(localized: value, table: "Ausgangstext", bundle: .module)
        }
        return String(localized: value, bundle: bundle)
    }
}

extension Localization {
    /// A name from a table of the domain logic (Vorlage, element, Gestaltungsoption …) in the app language.
    public static func display(_ name: String) -> String {
        text(String.LocalizationValue(name))
    }
}

/// Shorthand for localized texts of the domain logic.
func L(_ value: String.LocalizationValue) -> String {
    Localization.text(value)
}
