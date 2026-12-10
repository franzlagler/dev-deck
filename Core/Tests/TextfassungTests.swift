import Foundation
import Testing
@testable import DevDeckCore

@Suite("TextVersion")
struct TextVersionTests {
    private let deck = Deck(language: "de", slides: [
        Slide(id: "a", html: "<h2>Willkommen</h2><p>Hallo <strong>Welt</strong></p><h3>Ziel</h3>", notes: "Begrüßen"),
        Slide(id: "b", html: #"<h2>Code</h2><pre><code class="language-swift" data-steps="1 | 2">let x = 1 &lt; 2"# + "\n" + "let y = 2</code></pre>"),
        Slide(id: "c", html: #"<h2>Bild</h2><img src="medien/logo.png" alt="Logo der Firma"><p>Text <img src="medien/pfeil.png" alt="" role="presentation"> weiter</p>"#),
    ])

    private func html(withNotes: Bool = false, _ d: Deck? = nil) -> String {
        TextVersion.html(for: d ?? deck, withNotes: withNotes)
    }

    @Test func standaloneDocumentWithoutDesign() {
        let text = html()
        #expect(text.hasPrefix("<!doctype html>"))
        #expect(text.contains(#"<html lang="de">"#))
        #expect(text.contains(#"<meta charset="utf-8">"#))
        #expect(text.contains("<title>Willkommen – Textfassung</title>"))
        #expect(!text.contains("<style"))
        #expect(!text.contains("<script"))
        #expect(!text.contains("<link"))
        #expect(!text.contains("class="))
        #expect(!text.contains("style="))
    }

    @Test func deckTitleAndSlidesAsHeadings() {
        let text = html()
        #expect(text.contains("<h1>Willkommen</h1>"))
        #expect(text.contains("<h2>Folie 1: Willkommen</h2>"))
        #expect(text.contains("<h2>Folie 2: Code</h2>"))
        // The h2 of the slide ends up in the slide heading, the further levels remain (ADR 0035).
        #expect(text.contains("<h3>Ziel</h3>"))
        #expect(text.components(separatedBy: "<h1>").count == 2)
    }

    @Test func contentStaysWithStructure() {
        #expect(html().contains("<p>Hallo <strong>Welt</strong></p>"))
    }

    @Test func imagesAreToTheirTextAlternative() {
        let text = html()
        #expect(text.contains("<p>Bild: Logo der Firma</p>"))
        #expect(!text.contains("<img"))
        #expect(text.contains("<p>Text  weiter</p>"))  // decorative image is dropped
    }

    @Test func svgIsToItsTitle() {
        let d = Deck(language: "de", slides: [Slide(id: "s", html: #"<h2>S</h2><svg viewBox="0 0 10 10"><title>Ablauf der Anfrage</title><rect width="5" height="5"/></svg><svg aria-hidden="true"><rect/></svg>"#)])
        let text = html(d)
        #expect(text.contains("<p>Grafik: Ablauf der Anfrage</p>"))
        #expect(!text.contains("<svg"))
        #expect(!text.contains("<rect"))
    }

    @Test func codeCompletelyAsTextWithoutSteps() {
        let text = html()
        #expect(text.contains("<pre><code>let x = 1 &lt; 2\nlet y = 2</code></pre>"))
        #expect(!text.contains("data-steps"))
        #expect(!text.contains("hljs"))
    }

    @Test func buildingBlocksAreRegularListen() {
        let d = Deck(language: "de", slides: [Slide(id: "s", html: #"<h2>S</h2><ol class="flow-horizontal"><li><mark>A</mark></li><li>B</li></ol>"#)])
        #expect(html(d).contains("<ol><li><mark>A</mark></li><li>B</li></ol>"))
    }

    @Test func languageAndLinksRemain() {
        let d = Deck(language: "de", slides: [Slide(id: "s", html: #"<h2>S</h2><p lang="en" class="x">Hello</p><p><a href="https://example.com" style="color:red">Beispielseite</a></p>"#)])
        let text = html(d)
        #expect(text.contains(#"<p lang="en">Hello</p>"#))
        #expect(text.contains(#"<a href="https://example.com">Beispielseite</a>"#))
    }

    @Test func slideSpecificStylesFallOut() {
        let d = Deck(language: "de", slides: [Slide(id: "s", html: "<h2>S</h2><style>h1 { color: red }</style><p hidden>versteckt</p><p>sichtbar</p>")])
        let text = html(d)
        #expect(!text.contains("color: red"))
        #expect(!text.contains("hidden"))
        #expect(text.contains("<p>sichtbar</p>"))
    }

    @Test func slideWithoutTitle() {
        let d = Deck(language: "de", slides: [Slide(id: "s", html: "<p>Nur Text</p>")])
        let text = html(d)
        #expect(text.contains("<h1>Präsentation</h1>"))
        #expect(text.contains("<h2>Folie 1</h2>"))
    }

    @Test func notesOnlyWhenRequested() {
        #expect(!html(withNotes: false).contains("Begrüßen"))
        let with = html(withNotes: true)
        #expect(with.contains("<h3>Speaker Notes</h3>\n<p>Begrüßen</p>"))
        #expect(with.components(separatedBy: "Speaker Notes").count == 2)  // empty notes produce no section
    }

    @Test func slidesInReadingOrder() {
        let text = html()
        let positions = ["Folie 1", "Folie 2", "Folie 3"].map { text.range(of: $0)!.lowerBound }
        #expect(positions == positions.sorted())
    }
}
