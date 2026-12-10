import Foundation
import Testing
@testable import DevDeckCore

/// Texts in the deck follow the deck's language, not the app's (ADR 0013).
@Suite("Texts in the deck's language")
struct DecktexteTests {
    private func deck(_ sprache: String, notizen: String = "") -> Deck {
        Deck(sprache: sprache, slides: [
            Slide(id: "a", html: #"<h2>Hello</h2><img src="medien/x.png" alt="Logo"><pre><code class="language-swift" data-steps="1 | 2-3">a&#10;b&#10;c</code></pre>"#, notizen: notizen),
            Slide(id: "b", html: "<h2>Second</h2>"),
        ])
    }

    @Test func deutschFuerDeUndRegionen() {
        #expect(Decktexte(sprache: "de").folie == "Folie")
        #expect(Decktexte(sprache: "de-AT").folie == "Folie")
        #expect(Decktexte(sprache: "DE-ch").folie == "Folie")
    }

    @Test func exportBietetNurDeutschUndEnglischAn() {
        // Only these two languages does the app have for the texts in the deck (Folie, Weiter, Notizen …).
        #expect(Decktexte.sprachenZurWahl(aktuell: "de") == ["de", "en"])
        #expect(Decktexte.sprachenZurWahl(aktuell: "en") == ["de", "en"])
        // Regions belong to the language: „de-AT“ is listed under German, without a third row.
        #expect(Decktexte.sprachenZurWahl(aktuell: "de-AT") == ["de", "en", "de-AT"])
        // Another language that a deck already has (e.g. set by the agent) stays selectable so the selection is not empty.
        #expect(Decktexte.sprachenZurWahl(aktuell: "fr") == ["de", "en", "fr"])
    }

    @Test func englischFuerAlleAnderen() {
        #expect(Decktexte(sprache: "en").folie == "Slide")
        #expect(Decktexte(sprache: "en-GB").folie == "Slide")
        #expect(Decktexte(sprache: "fr").folie == "Slide")
    }

    @Test func geruestAufEnglisch() {
        let d = deck("en")
        let html = FolienGeruest.dokument(fuer: d.slides[0], in: d)
        #expect(html.contains(#"<section aria-roledescription="Slide" aria-label="Slide 1 of 2: Hello">"#))
        // Only CSS comments in the scaffold are German; none of it reaches screen readers.
        #expect(!html.contains(#""Folie"#) && !html.contains(" von 2"))
    }

    @Test func geruestBleibtDeutsch() {
        let d = deck("de")
        #expect(FolienGeruest.dokument(fuer: d.slides[1], in: d).contains(#"aria-roledescription="Folie" aria-label="Folie 2 von 2: Second""#))
    }

    @Test func htmlExportAufEnglisch() throws {
        let dateien = HTMLExport.dateien(fuer: deck("en", notizen: "Say hello"))
        let index = String(decoding: try #require(dateien["index.html"]), as: UTF8.self)
        let skript = String(decoding: try #require(dateien["steuerung.js"]), as: UTF8.self)
        for text in [#"aria-label="Presentation""#, ">Back<", ">Next<", ">Notes<", ">Start presentation<",
                     #"aria-roledescription="Slide" aria-label="Slide 1 of 2: Hello""#, "Lines 2 to 3", #"aria-label="Notes for slide"#] {
            #expect(index.contains(text), "\(text)")
        }
        for text in ["Reading mode", "Presentation mode", "Notes shown", "Notes hidden", "Step ${", " of ${"] {
            #expect(skript.contains(text), "\(text)")
        }
        #expect(!index.contains("Folie") && !index.contains("Zurück"))
        #expect(!skript.contains("Lesemodus") && !skript.contains("Schritt ${"))
    }

    @Test func htmlExportBleibtDeutsch() throws {
        let dateien = HTMLExport.dateien(fuer: deck("de"))
        let skript = String(decoding: try #require(dateien["steuerung.js"]), as: UTF8.self)
        #expect(skript.contains("Lesemodus") && skript.contains("Schritt ${"))
    }

    @Test func textfassungAufEnglisch() {
        let html = Textfassung.html(fuer: deck("en", notizen: "Say hello"), mitNotizen: true)
        #expect(html.contains("<title>Hello – Text version</title>"))
        #expect(html.contains("<p>Text version of the presentation with 2 slides.</p>"))
        #expect(html.contains("<h2>Slide 1: Hello</h2>"))
        #expect(html.contains("<h3>Speaker notes</h3>"))
        #expect(html.contains("Image: Logo"))
        #expect(!html.contains("Folie") && !html.contains("Bild:"))
    }

    @Test func zeilenBeschreibung() {
        #expect(CodeSchritte.beschreibung([2, 3, 4, 7], sprache: "en") == "Lines 2 to 4 and 7")
        #expect(CodeSchritte.beschreibung([5], sprache: "en") == "Line 5")
        #expect(CodeSchritte.beschreibung([1, 3, 5], sprache: "en") == "Lines 1, 3 and 5")
        #expect(CodeSchritte.beschreibung([], sprache: "en") == "no lines")
        #expect(CodeSchritte.beschreibung([2, 3], sprache: "de") == "Zeilen 2 bis 3")
    }

    @Test func neuesDeckInSeinerSprache() {
        #expect(Deck.neu(sprache: "en").slides[0].html.contains("<p>Subtitle</p>\n</hgroup>"))
        #expect(Deck.neu(sprache: "de").slides[0].html.contains("<p>Untertitel</p>\n</hgroup>"))
    }

    @Test func notizenseiteImPDF() {
        let en = Decktexte(sprache: "en")
        #expect(en.folieVon(3, 12) == "Slide 3 of 12")
        #expect(en.keineNotizen == "No notes for this slide.")
        #expect(Decktexte(sprache: "de").keineNotizen == "Keine Notizen zu dieser Folie.")
    }
}
