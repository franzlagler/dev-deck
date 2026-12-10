import Foundation
import Testing
@testable import DevDeckCore

@Suite("Textfassung")
struct TextfassungTests {
    private let deck = Deck(sprache: "de", slides: [
        Slide(id: "a", html: "<h2>Willkommen</h2><p>Hallo <strong>Welt</strong></p><h3>Ziel</h3>", notizen: "Begrüßen"),
        Slide(id: "b", html: #"<h2>Code</h2><pre><code class="language-swift" data-steps="1 | 2">let x = 1 &lt; 2"# + "\n" + "let y = 2</code></pre>"),
        Slide(id: "c", html: #"<h2>Bild</h2><img src="medien/logo.png" alt="Logo der Firma"><p>Text <img src="medien/pfeil.png" alt="" role="presentation"> weiter</p>"#),
    ])

    private func html(mitNotizen: Bool = false, _ d: Deck? = nil) -> String {
        Textfassung.html(fuer: d ?? deck, mitNotizen: mitNotizen)
    }

    @Test func eigenstaendigesDokumentOhneGestaltung() {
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

    @Test func decktitelUndFolienAlsUeberschriften() {
        let text = html()
        #expect(text.contains("<h1>Willkommen</h1>"))
        #expect(text.contains("<h2>Folie 1: Willkommen</h2>"))
        #expect(text.contains("<h2>Folie 2: Code</h2>"))
        // Die h2 der Slide steckt in der Folienüberschrift, die weiteren Ebenen bleiben (ADR 0035).
        #expect(text.contains("<h3>Ziel</h3>"))
        #expect(text.components(separatedBy: "<h1>").count == 2)
    }

    @Test func inhaltBleibtMitStruktur() {
        #expect(html().contains("<p>Hallo <strong>Welt</strong></p>"))
    }

    @Test func bilderWerdenZuIhrerTextalternative() {
        let text = html()
        #expect(text.contains("<p>Bild: Logo der Firma</p>"))
        #expect(!text.contains("<img"))
        #expect(text.contains("<p>Text  weiter</p>"))  // dekoratives Bild fällt weg
    }

    @Test func svgWirdZuSeinemTitel() {
        let d = Deck(sprache: "de", slides: [Slide(id: "s", html: #"<h2>S</h2><svg viewBox="0 0 10 10"><title>Ablauf der Anfrage</title><rect width="5" height="5"/></svg><svg aria-hidden="true"><rect/></svg>"#)])
        let text = html(d)
        #expect(text.contains("<p>Grafik: Ablauf der Anfrage</p>"))
        #expect(!text.contains("<svg"))
        #expect(!text.contains("<rect"))
    }

    @Test func codeVollstaendigAlsTextOhneSchritte() {
        let text = html()
        #expect(text.contains("<pre><code>let x = 1 &lt; 2\nlet y = 2</code></pre>"))
        #expect(!text.contains("data-steps"))
        #expect(!text.contains("hljs"))
    }

    @Test func bausteineWerdenNormaleListen() {
        let d = Deck(sprache: "de", slides: [Slide(id: "s", html: #"<h2>S</h2><ol class="flow-horizontal"><li><mark>A</mark></li><li>B</li></ol>"#)])
        #expect(html(d).contains("<ol><li><mark>A</mark></li><li>B</li></ol>"))
    }

    @Test func spracheUndLinksBleiben() {
        let d = Deck(sprache: "de", slides: [Slide(id: "s", html: #"<h2>S</h2><p lang="en" class="x">Hello</p><p><a href="https://example.com" style="color:red">Beispielseite</a></p>"#)])
        let text = html(d)
        #expect(text.contains(#"<p lang="en">Hello</p>"#))
        #expect(text.contains(#"<a href="https://example.com">Beispielseite</a>"#))
    }

    @Test func folieneigeneStileFallenWeg() {
        let d = Deck(sprache: "de", slides: [Slide(id: "s", html: "<h2>S</h2><style>h1 { color: red }</style><p hidden>versteckt</p><p>sichtbar</p>")])
        let text = html(d)
        #expect(!text.contains("color: red"))
        #expect(!text.contains("versteckt"))
        #expect(text.contains("<p>sichtbar</p>"))
    }

    @Test func folieOhneTitel() {
        let d = Deck(sprache: "de", slides: [Slide(id: "s", html: "<p>Nur Text</p>")])
        let text = html(d)
        #expect(text.contains("<h1>Präsentation</h1>"))
        #expect(text.contains("<h2>Folie 1</h2>"))
    }

    @Test func notizenNurWennGewuenscht() {
        #expect(!html(mitNotizen: false).contains("Begrüßen"))
        let mit = html(mitNotizen: true)
        #expect(mit.contains("<h3>Speaker Notes</h3>\n<p>Begrüßen</p>"))
        #expect(mit.components(separatedBy: "Speaker Notes").count == 2)  // leere Notizen erzeugen keinen Abschnitt
    }

    @Test func folienInLesereihenfolge() {
        let text = html()
        let positionen = ["Folie 1", "Folie 2", "Folie 3"].map { text.range(of: $0)!.lowerBound }
        #expect(positionen == positionen.sorted())
    }
}
