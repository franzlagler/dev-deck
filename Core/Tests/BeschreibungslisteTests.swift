import Foundation
import Testing
@testable import DevDeckCore

@Suite("Description list element")
struct DescriptionListTests {
    @Test func inCatalogBelowText() {
        #expect(SlidesElement.descriptionList.group == "Text")
        #expect(SlidesElement.descriptionList.name == "Beschreibungsliste")
        #expect(!SlidesElement.descriptionList.needsDialog)
        #expect(SlidesElement.search("dl").contains(.descriptionList))
        #expect(SlidesElement.search("glossar").contains(.descriptionList))
    }

    @Test func htmlInTheLanguageOfTheDecks() {
        let de = SlidesElement.descriptionList.html(in: Deck(language: "de", slides: []))
        #expect(de == "<dl>\n  <dt>Erster Begriff</dt>\n  <dd>Erklärung des ersten Begriffs</dd>\n  <dt>Zweiter Begriff</dt>\n  <dd>Erklärung des zweiten Begriffs</dd>\n</dl>")
        let en = SlidesElement.descriptionList.html(in: Deck(language: "en", slides: []))
        #expect(en?.contains("<dt>First term</dt>") == true)
    }

    @Test func withoutFindings() throws {
        let html = try #require(SlidesElement.descriptionList.html(in: Deck(language: "de", slides: [])))
        #expect(Rules.standard.check(Slide(id: "s", html: "<h2>Begriffe</h2>" + html)).isEmpty)
    }

    @Test func designFromTokens() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains("dt { font-weight: 700; margin: 0; }"))
        #expect(style.contains("dd { margin: 0 0 calc(var(--space-block) / 2); padding-left: 1.1em; }"))
        #expect(style.contains("dl > :last-child { margin-bottom: 0; }"))
    }

    @Test func textVersionKeepsTheStructure() {
        let slide = Slide(id: "a", html: "<h2>A</h2><dl><dt>API</dt><dd>Schnittstelle</dd></dl>")
        let html = TextVersion.html(for: Deck(language: "de", slides: [slide]), withNotes: false)
        #expect(html.contains("<dl><dt>API</dt><dd>Schnittstelle</dd></dl>"))
    }
}
