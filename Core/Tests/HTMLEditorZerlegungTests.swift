import Foundation
import Testing
@testable import DevDeckCore

@Suite("HTML-Zerlegung für den Editor")
struct HTMLEditorZerlegungTests {
    /// Liefert (Klasse, Textstelle) in Reihenfolge.
    private func stellen(_ text: String) -> [(String, String)] {
        let ns = text as NSString
        return HTMLEditorZerlegung.bereiche(fuer: text).map { ($0.klasse, ns.substring(with: $0.bereich)) }
    }

    private func enthaelt(_ text: String, _ klasse: String, _ stelle: String) -> Bool {
        stellen(text).contains { $0.0 == klasse && $0.1 == stelle }
    }

    @Test func halbfertigesTagWirdSofortErkannt() {
        #expect(enthaelt("<h2", "hljs-tag", "<"))
        #expect(enthaelt("<h2", "hljs-name", "h2"))
        #expect(enthaelt("<", "hljs-tag", "<"))
    }

    @Test func einzelnesKleinerzeichenWirdSofortGefaerbt() {
        #expect(enthaelt("<p>x</p>\n<\n<p>y</p>", "hljs-tag", "<"))
        #expect(stellen("<\n").first.map { $0 == ("hljs-tag", "<") } == true)
        #expect(stellen("<<p>").first.map { $0 == ("hljs-tag", "<") } == true)
        #expect(enthaelt("<<p>", "hljs-name", "p"))
        #expect(stellen("x<").contains { $0 == ("hljs-tag", "<") })
    }

    @Test func attributeOhneSchliessendeKlammer() {
        let text = #"<p class="gross" id"#
        #expect(enthaelt(text, "hljs-attr", "class"))
        #expect(enthaelt(text, "hljs-string", #""gross""#))
        #expect(enthaelt(text, "hljs-attr", "id"))
    }

    @Test func offenerWertReichtBisZeilenende() {
        let text = "<a href=\"https://exa\nweiter"
        #expect(enthaelt(text, "hljs-string", "\"https://exa"))
        #expect(!stellen(text).contains { $0.1.contains("weiter") })
    }

    @Test func vollstaendigesTag() {
        let text = #"<img src="medien/a.png" alt="A"/>"#
        #expect(enthaelt(text, "hljs-name", "img"))
        #expect(enthaelt(text, "hljs-attr", "alt"))
        #expect(enthaelt(text, "hljs-tag", "/>"))
    }

    @Test func schliessendesTag() {
        #expect(enthaelt("</p>", "hljs-tag", "</"))
        #expect(enthaelt("</p>", "hljs-name", "p"))
        #expect(enthaelt("</p>", "hljs-tag", ">"))
    }

    @Test func textZwischenTagsBleibtUngefaerbt() {
        #expect(!stellen("<p>Hallo Welt</p>").contains { $0.1.contains("Hallo") })
    }

    @Test func offenerKommentarReichtBisZumEnde() {
        #expect(enthaelt("<p>x</p><!-- noch offen\n<b>", "hljs-comment", "<!-- noch offen\n<b>"))
        #expect(enthaelt("<!-- zu --><p>", "hljs-comment", "<!-- zu -->"))
        #expect(enthaelt("<!-- zu --><p>", "hljs-name", "p"))
    }

    @Test func entities() {
        #expect(enthaelt("a &lt; b &amp;&#8212;", "hljs-number", "&lt;"))
        #expect(enthaelt("a &lt; b &amp;&#8212;", "hljs-number", "&#8212;"))
    }

    @Test func doctype() {
        #expect(enthaelt("<!doctype html>", "hljs-meta", "<!doctype html>"))
    }

    @Test func kleinerzeichenImTextIstKeinTag() {
        #expect(!stellen("a < b").contains { $0.0 == "hljs-name" })
    }

    @Test func styleInhaltWirdAlsCSSGefaerbt() {
        let text = "<style>p { color: var(--color-text); }</style>"
        #expect(enthaelt(text, "hljs-name", "style"))
        #expect(stellen(text).contains { $0.0 == "hljs-attribute" && $0.1 == "color" })
        #expect(enthaelt(text, "hljs-name", "style") && stellen(text).filter { $0.0 == "hljs-name" }.count == 2)
    }

    @Test func offenerStyleBlockWirdBisZumEndeAlsCSSGefaerbt() {
        let text = "<style>p { color: red"
        #expect(stellen(text).contains { $0.0 == "hljs-attribute" && $0.1 == "color" })
    }

    @Test func bereicheSindGueltigBeiUmlautenUndEmoji() {
        let text = "<p title=\"Größe 🎉\">Ä</p><"
        let ns = text as NSString
        #expect(HTMLEditorZerlegung.bereiche(fuer: text).allSatisfy { NSMaxRange($0.bereich) <= ns.length && $0.bereich.length > 0 })
        #expect(enthaelt(text, "hljs-string", "\"Größe 🎉\""))
    }
}
