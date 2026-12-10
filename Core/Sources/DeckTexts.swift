import Foundation

/// Texts that appear in the deck itself – in the language of the deck, not of the app (ADR 0013).
/// German for `de` and `de-*`, otherwise English.
public struct DeckTexts: Sendable {
    public let german: Bool

    public init(language: String) {
        german = language.lowercased().hasPrefix("de")
    }

    /// Languages in which the app has texts in the deck itself – only these are offered by the export. The language a deck already carries
    /// (e.g. “de-AT” or set by the agent) is kept so that the selection is not empty.
    public static func languagesForChoice(current: String) -> [String] {
        let offer = ["de", "en"]
        return offer.contains(current) ? offer : offer + [current]
    }

    private func t(_ de: String, _ en: String) -> String { german ? de : en }

    // MARK: Slides

    /// Value of `aria-roledescription`.
    public var slide: String { t("Folie", "Slide") }
    public func slideOf(_ number: Int, _ count: Int) -> String {
        t("Folie \(number) von \(count)", "Slide \(number) of \(count)")
    }
    public func slideNumber(_ number: Int) -> String { t("Folie \(number)", "Slide \(number)") }
    public var presentation: String { t("Präsentation", "Presentation") }

    // MARK: HTML export

    public var back: String { t("Zurück", "Back") }
    public var next: String { t("Weiter", "Next") }
    public var notes: String { t("Notizen", "Notes") }
    public func notesToSlide(_ number: Int) -> String { t("Notizen zu Folie \(number)", "Notes for slide \(number)") }
    public var talkStart: String { t("Vortrag starten", "Start presentation") }
    public var readingMode: String { t("Lesemodus", "Reading mode") }
    public var presentationMode: String { t("Vortragsmodus", "Presentation mode") }
    public var notesShown: String { t("Notizen eingeblendet", "Notes shown") }
    public var notesHidden: String { t("Notizen ausgeblendet", "Notes hidden") }
    /// Words for “Schritt 2 von 5” (German) in the controls of the HTML export.
    public var step: String { t("Schritt", "Step") }
    public var of: String { t("von", "of") }

    // MARK: Text version and PDF

    public var textVersion: String { t("Textfassung", "Text version") }
    public func textVersionIntroduction(_ count: Int) -> String {
        german
            ? "Textfassung der Präsentation mit \(count) \(count == 1 ? "Folie" : "Folien")."
            : "Text version of the presentation with \(count) \(count == 1 ? "slide" : "slides")."
    }
    public var speakerNotes: String { t("Speaker Notes", "Speaker notes") }
    public func image(_ alt: String) -> String { t("Bild: \(alt)", "Image: \(alt)") }
    public func graphic(_ name: String) -> String { t("Grafik: \(name)", "Graphic: \(name)") }
    public var noNotes: String { t("Keine Notizen zu dieser Folie.", "No notes for this slide.") }

    // MARK: Code highlighting

    /// “Zeilen 2 bis 4 und 7” (German) or “Lines 2 to 4 and 7”.
    func lines(_ groups: [[Int]], count: Int) -> String {
        let parts = groups.map { $0.count == 1 ? "\($0[0])" : "\($0.first!) \(t("bis", "to")) \($0.last!)" }
        let list: String
        switch parts.count {
        case 0: return t("keine Zeilen", "no lines")
        case 1: list = parts[0]
        default: list = parts.dropLast().joined(separator: ", ") + " \(t("und", "and")) " + parts.last!
        }
        return (count == 1 ? t("Zeile ", "Line ") : t("Zeilen ", "Lines ")) + list
    }
}
