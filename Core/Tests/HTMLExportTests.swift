import Foundation
import Testing
@testable import DevDeckCore

@Suite("Notizen als HTML")
struct NotizenHTMLTests {
    @Test func absaetzeUndZeilenumbrueche() {
        #expect(NotizenHTML.html("Erster Absatz\nzweite Zeile\n\nZweiter Absatz") == "<p>Erster Absatz<br>zweite Zeile</p>\n<p>Zweiter Absatz</p>")
    }

    @Test func listen() {
        #expect(NotizenHTML.html("- eins\n- zwei") == "<ul><li>eins</li><li>zwei</li></ul>")
        #expect(NotizenHTML.html("1. eins\n2. zwei") == "<ol><li>eins</li><li>zwei</li></ol>")
    }

    @Test func hervorhebungen() {
        // Code gibt es in Notizen nicht; Backticks bleiben Text.
        #expect(NotizenHTML.html("**fett** und *kursiv* und `code`") == "<p><strong>fett</strong> und <em>kursiv</em> und `code`</p>")
    }

    @Test func htmlWirdMaskiert() {
        #expect(NotizenHTML.html("<script>x</script> & so") == "<p>&lt;script&gt;x&lt;/script&gt; &amp; so</p>")
    }

    @Test func leer() {
        #expect(NotizenHTML.html("   ") == "")
    }
}

@Suite("HTML-Export")
struct HTMLExportTests {
    private var deck: Deck {
        var d = Deck(sprache: "de", slides: [
            Slide(id: "a", html: "<h2>Willkommen</h2><p>Hallo</p>", notizen: "Begrüßen"),
            Slide(id: "b", html: #"<h2>Code</h2><pre><code class="language-swift" data-steps="1 | 2">let x = 1"# + "\n" + "let y = 2</code></pre>"),
            Slide(id: "c", html: #"<h2>Bild</h2><img src="medien/logo.png" alt="Logo">"#),
        ], theme: Theme(name: "Firma", werte: ["color-accent": "#004488"]))
        d.medien["logo.png"] = Data([1, 2, 3])
        return d
    }

    private func text(_ datei: String) -> String {
        String(decoding: HTMLExport.dateien(fuer: deck)[datei] ?? Data(), as: UTF8.self)
    }

    @Test func exportSchaltetBewegungBeiReduzierterBewegungAb() {
        let css = String(decoding: HTMLExport.dateien(fuer: Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>T</h2>")]))["stil.css"] ?? Data(), as: UTF8.self)
        #expect(css.contains("@media (prefers-reduced-motion: reduce)"))
        #expect(css.contains("animation-duration: 0.01ms !important"))
        #expect(css.contains("transition-duration: 0.01ms !important"))
    }

    @Test func dateienImOrdner() {
        let dateien = HTMLExport.dateien(fuer: deck)
        #expect(Set(dateien.keys) == Set(["index.html", "stil.css", "steuerung.js", "medien/logo.png"]).union(Schriften.alle.keys))
        #expect(dateien["medien/logo.png"] == Data([1, 2, 3]))
    }

    @Test func dokumentKopf() {
        let index = text("index.html")
        #expect(index.hasPrefix("<!doctype html>"))
        #expect(index.contains(#"<html lang="de">"#))
        #expect(index.contains("<title>Willkommen</title>"))
        #expect(index.contains(#"<meta name="viewport""#))
        #expect(index.contains(#"<link rel="stylesheet" href="stil.css">"#))
        #expect(index.contains(#"<script src="steuerung.js"></script>"#))
    }

    @Test func startetImLesemodus() {
        #expect(text("index.html").contains(#"<body class="reading-mode no-js">"#))
    }

    @Test func folienMitAnsageUndAnker() {
        let index = text("index.html")
        #expect(index.contains(#"id="folie-1""#))
        #expect(index.contains(#"aria-roledescription="Folie" aria-label="Folie 2 von 3: Code""#))
    }

    @Test func notizenUnterDerFolie() {
        let index = text("index.html")
        #expect(index.contains(#"<aside class="notes" aria-label="Notizen zu Folie 1"><p>Begrüßen</p></aside>"#))
        #expect(!index.contains(#"aria-label="Notizen zu Folie 2""#))  // keine leeren Notizen
    }

    @Test func codeIstEingefaerbtUndHatSchrittdaten() {
        let index = text("index.html")
        #expect(index.contains(#"<span class="hljs-keyword">let</span>"#))
        #expect(index.contains(#"data-step-lines="[[0,[1]],[0,[2]]]""#))
        #expect(index.contains(#"data-step-announcements="Zeile 1|Zeile 2""#))
        #expect(index.contains(#"<span class="line">"#))
    }

    @Test func liveRegionUndSteuerung() {
        let index = text("index.html")
        #expect(index.contains(#"aria-live="polite""#))
        #expect(index.contains(#"<nav class="controls" aria-label="Präsentation" hidden>"#))
        for knopf in ["Zurück", "Weiter", "Vortrag starten", "Notizen"] {
            #expect(index.contains(">\(knopf)</button>"), "\(knopf)")
        }
    }

    @Test func stilMitKonkretenThemeWerten() {
        let stil = text("stil.css")
        #expect(stil.contains(":root {"))
        #expect(stil.contains("--color-accent: #004488;"))
        #expect(stil.contains(".reading-mode"))
        #expect(stil.contains(".presenting-mode"))
        #expect(stil.contains("section[aria-roledescription]"))
    }

    @Test func schmaleFensterVerkleinernDieFolien() {
        #expect(text("stil.css").contains("grid-template-columns: minmax(0, 1fr)"))
    }

    @Test func steuerungKenntTasten() {
        let js = text("steuerung.js")
        for taste in ["ArrowRight", "ArrowLeft", "PageDown", "Escape", "Home", "End"] {
            #expect(js.contains(taste), "\(taste)")
        }
        #expect(js.contains("no-js"))
    }

    @Test func ohneZielEinesNetzes() {
        // Der SVG-Namensraum in eingebetteten Symbolen ist eine Kennung, kein Ziel – der Browser lädt dort nichts.
        let alles = (text("index.html") + text("stil.css") + text("steuerung.js"))
            .replacingOccurrences(of: "xmlns='http://www.w3.org/2000/svg'", with: "")
        #expect(!alles.contains("http://"))
        #expect(!alles.contains("https://cdn"))
    }
}
