import Foundation
import Testing
@testable import DevDeckCore

@Suite("Autorenname und neue Decks")
struct EinstellungenCoreTests {
    private let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])

    @Test func htmlExportNenntDenAutor() {
        let index = String(decoding: HTMLExport.dateien(fuer: deck, autor: "Erika \"Muster\" & Co")["index.html"]!, as: UTF8.self)
        #expect(index.contains(#"<meta name="author" content="Erika &quot;Muster&quot; &amp; Co">"#))
    }

    @Test func ohneAutorKeinMeta() {
        let index = String(decoding: HTMLExport.dateien(fuer: deck, autor: "  ")["index.html"]!, as: UTF8.self)
        #expect(!index.contains("name=\"author\""))
        #expect(HTMLExport.dateien(fuer: deck) == HTMLExport.dateien(fuer: deck, autor: ""))
    }

    @Test func textfassungNenntDenAutor() {
        #expect(Textfassung.html(fuer: deck, mitNotizen: false, autor: "Erika Muster").contains(#"<meta name="author" content="Erika Muster">"#))
        #expect(!Textfassung.html(fuer: deck, mitNotizen: false).contains("author"))
    }

    @Test func neuesDeckMitSpracheUndTheme() {
        let theme = Theme(name: "Firma", werte: ["color-accent": "#004488"])
        let neu = Deck.neu(sprache: "en", theme: theme)
        #expect(neu.sprache == "en")
        #expect(neu.theme == theme)
        #expect(neu.slides.count == 1)
        #expect(Regelwerk.standard.pruefe(neu).isEmpty)
    }
}
