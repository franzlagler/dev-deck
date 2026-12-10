import Foundation
import Testing
@testable import DevDeckCore

@Suite("Author name and new decks")
struct SettingsCoreTests {
    private let deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])

    @Test func htmlExportNamesTheAuthor() {
        let index = String(decoding: HTMLExport.files(for: deck, author: "Erika \"Muster\" & Co")["index.html"]!, as: UTF8.self)
        #expect(index.contains(#"<meta name="author" content="Erika &quot;Muster&quot; &amp; Co">"#))
    }

    @Test func withoutAuthorNoMeta() {
        let index = String(decoding: HTMLExport.files(for: deck, author: "  ")["index.html"]!, as: UTF8.self)
        #expect(!index.contains("name=\"author\""))
        #expect(HTMLExport.files(for: deck) == HTMLExport.files(for: deck, author: ""))
    }

    @Test func textVersionNamesTheAuthor() {
        #expect(TextVersion.html(for: deck, withNotes: false, author: "Erika Muster").contains(#"<meta name="author" content="Erika Muster">"#))
        #expect(!TextVersion.html(for: deck, withNotes: false).contains("author"))
    }

    @Test func newDeckWithLanguageAndTheme() {
        let theme = Theme(name: "Firma", values: ["color-accent": "#004488"])
        let new = Deck.new(language: "en", theme: theme)
        #expect(new.language == "en")
        #expect(new.theme == theme)
        #expect(new.slides.count == 1)
        #expect(Rules.standard.check(new).isEmpty)
    }
}
