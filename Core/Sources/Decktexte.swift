import Foundation

/// Texte, die im Deck selbst stehen – in der Sprache des Decks, nicht der App (ADR 0013).
/// Deutsch für `de` und `de-*`, sonst Englisch.
public struct Decktexte: Sendable {
    public let deutsch: Bool

    public init(sprache: String) {
        deutsch = sprache.lowercased().hasPrefix("de")
    }

    /// Sprachen, in denen die App Texte im Deck selbst hat – nur diese bietet der Export an. Die Sprache, die ein Deck schon trägt
    /// (z. B. „de-AT“ oder vom Agent gesetzt), bleibt dabei, damit die Auswahl nicht leer ist.
    public static func sprachenZurWahl(aktuell: String) -> [String] {
        let angebot = ["de", "en"]
        return angebot.contains(aktuell) ? angebot : angebot + [aktuell]
    }

    private func t(_ de: String, _ en: String) -> String { deutsch ? de : en }

    // MARK: Folien

    /// Wert von `aria-roledescription`.
    public var folie: String { t("Folie", "Slide") }
    public func folieVon(_ nummer: Int, _ anzahl: Int) -> String {
        t("Folie \(nummer) von \(anzahl)", "Slide \(nummer) of \(anzahl)")
    }
    public func folieNummer(_ nummer: Int) -> String { t("Folie \(nummer)", "Slide \(nummer)") }
    public var praesentation: String { t("Präsentation", "Presentation") }

    // MARK: HTML-Export

    public var zurueck: String { t("Zurück", "Back") }
    public var weiter: String { t("Weiter", "Next") }
    public var notizen: String { t("Notizen", "Notes") }
    public func notizenZuFolie(_ nummer: Int) -> String { t("Notizen zu Folie \(nummer)", "Notes for slide \(nummer)") }
    public var vortragStarten: String { t("Vortrag starten", "Start presentation") }
    public var lesemodus: String { t("Lesemodus", "Reading mode") }
    public var vortragsmodus: String { t("Vortragsmodus", "Presentation mode") }
    public var notizenEingeblendet: String { t("Notizen eingeblendet", "Notes shown") }
    public var notizenAusgeblendet: String { t("Notizen ausgeblendet", "Notes hidden") }
    /// Wörter für „Schritt 2 von 5“ in der Steuerung des HTML-Exports.
    public var schritt: String { t("Schritt", "Step") }
    public var von: String { t("von", "of") }

    // MARK: Textfassung und PDF

    public var textfassung: String { t("Textfassung", "Text version") }
    public func textfassungEinleitung(_ anzahl: Int) -> String {
        deutsch
            ? "Textfassung der Präsentation mit \(anzahl) \(anzahl == 1 ? "Folie" : "Folien")."
            : "Text version of the presentation with \(anzahl) \(anzahl == 1 ? "slide" : "slides")."
    }
    public var speakerNotes: String { t("Speaker Notes", "Speaker notes") }
    public func bild(_ alt: String) -> String { t("Bild: \(alt)", "Image: \(alt)") }
    public func grafik(_ name: String) -> String { t("Grafik: \(name)", "Graphic: \(name)") }
    public var keineNotizen: String { t("Keine Notizen zu dieser Folie.", "No notes for this slide.") }

    // MARK: Code-Hervorhebung

    /// „Zeilen 2 bis 4 und 7“ bzw. „Lines 2 to 4 and 7“.
    func zeilen(_ gruppen: [[Int]], anzahl: Int) -> String {
        let teile = gruppen.map { $0.count == 1 ? "\($0[0])" : "\($0.first!) \(t("bis", "to")) \($0.last!)" }
        let liste: String
        switch teile.count {
        case 0: return t("keine Zeilen", "no lines")
        case 1: liste = teile[0]
        default: liste = teile.dropLast().joined(separator: ", ") + " \(t("und", "and")) " + teile.last!
        }
        return (anzahl == 1 ? t("Zeile ", "Line ") : t("Zeilen ", "Lines ")) + liste
    }
}
