import Foundation
import Testing
@testable import DevDeckCore

@Suite("Element Beschreibungsliste")
struct BeschreibungslisteTests {
    @Test func imKatalogUnterText() {
        #expect(FolienElement.beschreibungsliste.gruppe == "Text")
        #expect(FolienElement.beschreibungsliste.name == "Beschreibungsliste")
        #expect(!FolienElement.beschreibungsliste.brauchtDialog)
        #expect(FolienElement.suche("dl").contains(.beschreibungsliste))
        #expect(FolienElement.suche("glossar").contains(.beschreibungsliste))
    }

    @Test func htmlInDerSpracheDesDecks() {
        let de = FolienElement.beschreibungsliste.html(in: Deck(sprache: "de", slides: []))
        #expect(de == "<dl>\n  <dt>Erster Begriff</dt>\n  <dd>Erklärung des ersten Begriffs</dd>\n  <dt>Zweiter Begriff</dt>\n  <dd>Erklärung des zweiten Begriffs</dd>\n</dl>")
        let en = FolienElement.beschreibungsliste.html(in: Deck(sprache: "en", slides: []))
        #expect(en?.contains("<dt>First term</dt>") == true)
    }

    @Test func ohneBefunde() throws {
        let html = try #require(FolienElement.beschreibungsliste.html(in: Deck(sprache: "de", slides: [])))
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>Begriffe</h2>" + html)).isEmpty)
    }

    @Test func gestaltungAusTokens() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains("dt { font-weight: 700; margin: 0; }"))
        #expect(stil.contains("dd { margin: 0 0 calc(var(--space-block) / 2); padding-left: 1.1em; }"))
        #expect(stil.contains("dl > :last-child { margin-bottom: 0; }"))
    }

    @Test func textfassungBehaeltDieStruktur() {
        let slide = Slide(id: "a", html: "<h2>A</h2><dl><dt>API</dt><dd>Schnittstelle</dd></dl>")
        let html = Textfassung.html(fuer: Deck(sprache: "de", slides: [slide]), mitNotizen: false)
        #expect(html.contains("<dl><dt>API</dt><dd>Schnittstelle</dd></dl>"))
    }
}
