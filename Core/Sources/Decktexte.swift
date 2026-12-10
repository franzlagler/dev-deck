import Foundation

/// Texts that appear in the deck itself – in the language of the deck, not of the app (ADR 0013).
/// German for `de` and `de-*`, otherwise English.
public struct Decktexte: Sendable {
    public let deutsch: Bool

    public init(sprache: String) {
        deutsch = sprache.lowercased().hasPrefix("de")
    }

    /// Languages in which the app has texts in the deck itself – only these are offered by the export. The language a deck already carries
    /// (e.g. „de-AT“ or set by the agent) is kept so that the selection is not empty.
    public static func sprachenZurWahl(aktuell: String) -> [String] {
        let angebot = ["de", "en"]
        return angebot.contains(aktuell) ? angebot : angebot + [aktuell]
    }

    private func t(_ de: String, _ en: String) -> String { deutsch ? de : en }

    // MARK: Slides

    /// Value of `aria-roledescription`.
    public var folie: String { t("Folie", "Slide") }
    public func folieVon(_ nummer: Int, _ anzahl: Int) -> String {
        t("Folie \(nummer) von \(anzahl)", "Slide \(nummer) of \(anzahl)")
    }
    public func folieNummer(_ nummer: Int) -> String { t("Folie \(nummer)", "Slide \(nummer)") }
    public var praesentation: String { t("Präsentation", "Presentation") }

    // MARK: HTML export

    public var zurueck: String { t("Zurück", "Back") }
    public var weiter: String { t("Weiter", "Next") }
    public var notizen: String { t("Notizen", "Notes") }
    public func notizenZuFolie(_ nummer: Int) -> String { t("Notizen zu Folie \(nummer)", "Notes for slide \(nummer)") }
    public var vortragStarten: String { t("Vortrag starten", "Start presentation") }
    public var lesemodus: String { t("Lesemodus", "Reading mode") }
    public var vortragsmodus: String { t("Vortragsmodus", "Presentation mode") }
    public var notizenEingeblendet: String { t("Notizen eingeblendet", "Notes shown") }
    public var notizenAusgeblendet: String { t("Notizen ausgeblendet", "Notes hidden") }
    /// Words for „Schritt 2 von 5“ in the controls of the HTML export.
    public var schritt: String { t("Schritt", "Step") }
    public var von: String { t("von", "of") }

    // MARK: Text version and PDF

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

    // MARK: Code highlighting

    /// „Zeilen 2 bis 4 und 7“ or „Lines 2 to 4 and 7“.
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
