import Foundation
import Testing
@testable import DevDeckCore

/// Texts in the deck follow the deck's language, not the app's (ADR 0013).
@Suite("Texts in the deck's language")
struct DeckTextsTests {
    private func deck(_ language: String, notes: String = "") -> Deck {
        Deck(language: language, slides: [
            Slide(id: "a", html: #"<h2>Hello</h2><img src="medien/x.png" alt="Logo"><pre><code class="language-swift" data-steps="1 | 2-3">a&#10;b&#10;c</code></pre>"#, notes: notes),
            Slide(id: "b", html: "<h2>Second</h2>"),
        ])
    }

    @Test func germanForDeAndRegions() {
        #expect(DeckTexts(language: "de").slide == "Folie")
        #expect(DeckTexts(language: "de-at").slide == "Folie")
        #expect(DeckTexts(language: "de-ch").slide == "Folie")
    }

    @Test func exportOffersOnlyGermanAndEnglishAn() {
        // Only these two languages does the app have for the texts in the deck (Folie, Weiter, Notizen …).
        #expect(DeckTexts.languagesForChoice(current: "de") == ["de", "en"])
        #expect(DeckTexts.languagesForChoice(current: "en") == ["de", "en"])
        // Regions belong to the language: „de-AT“ is listed under German, without a third row.
        #expect(DeckTexts.languagesForChoice(current: "de-at") == ["de", "en", "de-at"])
        // Another language that a deck already has (e.g. set by the agent) stays selectable so the selection is not empty.
        #expect(DeckTexts.languagesForChoice(current: "fr") == ["de", "en", "fr"])
    }

    @Test func englishForAllOthers() {
        #expect(DeckTexts(language: "en").slide == "Slide")
        #expect(DeckTexts(language: "en-gb").slide == "Slide")
        #expect(DeckTexts(language: "fr").slide == "Slide")
    }

    @Test func scaffoldOnEnglish() {
        let d = deck("en")
        let html = SlidesScaffold.document(for: d.slides[0], in: d)
        #expect(html.contains(#"<section aria-roledescription="Slide" aria-label="Slide 1 of 2: Hello">"#))
        // Only CSS comments in the scaffold are German; none of it reaches screen readers.
        #expect(!html.contains(#""Folie"#) && !html.contains(" von 2"))
    }

    @Test func scaffoldStaysGerman() {
        let d = deck("de")
        #expect(SlidesScaffold.document(for: d.slides[1], in: d).contains(#"aria-roledescription="Folie" aria-label="Folie 2 von 2: Second""#))
    }

    @Test func htmlExportOnEnglish() throws {
        let files = HTMLExport.files(for: deck("en", notes: "Say hello"))
        let index = String(decoding: try #require(files["index.html"]), as: UTF8.self)
        let script = String(decoding: try #require(files["steuerung.js"]), as: UTF8.self)
        for text in [#"aria-label="Presentation""#, ">Back<", ">Next<", ">Notes<", ">Start presentation<",
                     #"aria-roledescription="Slide" aria-label="Slide 1 of 2: Hello""#, "Lines 2 to 3", #"aria-label="Notes for slide"#] {
            #expect(index.contains(text), "\(text)")
        }
        for text in ["Reading mode", "Presentation mode", "Notes shown", "Notes hidden", "Step ${", " of ${"] {
            #expect(script.contains(text), "\(text)")
        }
        #expect(!index.contains("Folie") && !index.contains("Zurück"))
        #expect(!script.contains("ReadingMode") && !script.contains("Schritt ${"))
    }

    @Test func htmlExportStaysGerman() throws {
        let files = HTMLExport.files(for: deck("de"))
        let script = String(decoding: try #require(files["steuerung.js"]), as: UTF8.self)
        #expect(script.contains("ReadingMode") && script.contains("Schritt ${"))
    }

    @Test func textVersionOnEnglish() {
        let html = TextVersion.html(for: deck("en", notes: "Say hello"), withNotes: true)
        #expect(html.contains("<title>Hello – Text version</title>"))
        #expect(html.contains("<p>Text version of the presentation with 2 slides.</p>"))
        #expect(html.contains("<h2>Slide 1: Hello</h2>"))
        #expect(html.contains("<h3>Speaker notes</h3>"))
        #expect(html.contains("Image: Logo"))
        #expect(!html.contains("Folie") && !html.contains("Bild:"))
    }

    @Test func linesDescription() {
        #expect(CodeSteps.description([2, 3, 4, 7], language: "en") == "Lines 2 to 4 and 7")
        #expect(CodeSteps.description([5], language: "en") == "Line 5")
        #expect(CodeSteps.description([1, 3, 5], language: "en") == "Lines 1, 3 and 5")
        #expect(CodeSteps.description([], language: "en") == "no lines")
        #expect(CodeSteps.description([2, 3], language: "de") == "Zeilen 2 bis 3")
    }

    @Test func newDeckInItsLanguage() {
        #expect(Deck.new(language: "en").slides[0].html.contains("<p>Subtitle</p>\n</hgroup>"))
        #expect(Deck.new(language: "de").slides[0].html.contains("<p>Untertitel</p>\n</hgroup>"))
    }

    @Test func notesPageInPDF() {
        let en = DeckTexts(language: "en")
        #expect(en.slideOf(3, 12) == "Slide 3 of 12")
        #expect(en.noNotes == "No notes for this slide.")
        #expect(DeckTexts(language: "de").noNotes == "Keine Notizen zu dieser Folie.")
    }
}
