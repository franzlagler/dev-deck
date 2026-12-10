import Foundation
import Testing
@testable import DevDeckCore

@Suite("Notes as HTML")
struct NotesHTMLTests {
    @Test func paragraphsAndLineBreaks() {
        #expect(NotesHTML.html("Erster Absatz\nzweite Zeile\n\nZweiter Absatz") == "<p>Erster Absatz<br>zweite Zeile</p>\n<p>Zweiter Absatz</p>")
    }

    @Test func listen() {
        #expect(NotesHTML.html("- eins\n- zwei") == "<ul><li>eins</li><li>zwei</li></ul>")
        #expect(NotesHTML.html("1. eins\n2. zwei") == "<ol><li>eins</li><li>zwei</li></ol>")
    }

    @Test func highlights() {
        // There is no code in notes; backticks remain text.
        #expect(NotesHTML.html("**fett** und *kursiv* und `code`") == "<p><strong>fett</strong> und <em>kursiv</em> und `code`</p>")
    }

    @Test func htmlIsMasked() {
        #expect(NotesHTML.html("<script>x</script> & so") == "<p>&lt;script&gt;x&lt;/script&gt; &amp; so</p>")
    }

    @Test func empty() {
        #expect(NotesHTML.html("   ") == "")
    }
}

@Suite("HTML export")
struct HTMLExportTests {
    private var deck: Deck {
        var d = Deck(language: "de", slides: [
            Slide(id: "a", html: "<h2>Willkommen</h2><p>Hallo</p>", notes: "Begrüßen"),
            Slide(id: "b", html: #"<h2>Code</h2><pre><code class="language-swift" data-steps="1 | 2">let x = 1"# + "\n" + "let y = 2</code></pre>"),
            Slide(id: "c", html: #"<h2>Bild</h2><img src="medien/logo.png" alt="Logo">"#),
        ], theme: Theme(name: "Firma", values: ["color-accent": "#004488"]))
        d.media["logo.png"] = Data([1, 2, 3])
        return d
    }

    private func text(_ file: String) -> String {
        String(decoding: HTMLExport.files(for: deck)[file] ?? Data(), as: UTF8.self)
    }

    @Test func exportSwitchesMotionAtReducedMotionFrom() {
        let css = String(decoding: HTMLExport.files(for: Deck(language: "de", slides: [Slide(id: "a", html: "<h2>T</h2>")]))["stil.css"] ?? Data(), as: UTF8.self)
        #expect(css.contains("@media (prefers-reduced-motion: reduce)"))
        #expect(css.contains("animation-duration: 0.01ms !important"))
        #expect(css.contains("transition-duration: 0.01ms !important"))
    }

    @Test func filesInFolder() {
        let files = HTMLExport.files(for: deck)
        #expect(Set(files.keys) == Set(["index.html", "stil.css", "steuerung.js", "medien/logo.png"]).union(Fonts.all.keys))
        #expect(files["medien/logo.png"] == Data([1, 2, 3]))
    }

    @Test func documentHeader() {
        let index = text("index.html")
        #expect(index.hasPrefix("<!doctype html>"))
        #expect(index.contains(#"<html lang="de">"#))
        #expect(index.contains("<title>Willkommen</title>"))
        #expect(index.contains(#"<meta name="viewport""#))
        #expect(index.contains(#"<link rel="stylesheet" href="stil.css">"#))
        #expect(index.contains(#"<script src="steuerung.js"></script>"#))
    }

    @Test func startsInReadingMode() {
        #expect(text("index.html").contains(#"<body class="reading-mode no-js">"#))
    }

    @Test func slidesWithAnnouncementAndAnchor() {
        let index = text("index.html")
        #expect(index.contains(#"id="folie-1""#))
        #expect(index.contains(#"aria-roledescription="Folie" aria-label="Folie 2 von 3: Code""#))
    }

    @Test func notesBelowTheSlide() {
        let index = text("index.html")
        #expect(index.contains(#"<aside class="notes" aria-label="Notizen zu Folie 1"><p>Begrüßen</p></aside>"#))
        #expect(!index.contains(#"aria-label="Notizen zu Folie 2""#))  // no empty notes
    }

    @Test func codeIsColorizedAndHasStepData() {
        let index = text("index.html")
        #expect(index.contains(#"<span class="hljs-keyword">let</span>"#))
        #expect(index.contains(#"data-step-lines="[[0,[1]],[0,[2]]]""#))
        #expect(index.contains(#"data-step-announcements="Zeile 1|Zeile 2""#))
        #expect(index.contains(#"<span class="line">"#))
    }

    @Test func liveRegionAndControls() {
        let index = text("index.html")
        #expect(index.contains(#"aria-live="polite""#))
        #expect(index.contains(#"<nav class="controls" aria-label="Präsentation" hidden>"#))
        for button in ["Zurück", "Weiter", "Vortrag starten", "Notizen"] {
            #expect(index.contains(">\(button)</button>"), "\(button)")
        }
    }

    @Test func styleWithConcreteThemeValues() {
        let style = text("stil.css")
        #expect(style.contains(":root {"))
        #expect(style.contains("--color-accent: #004488;"))
        #expect(style.contains(".reading-mode"))
        #expect(style.contains(".presenting-mode"))
        #expect(style.contains("section[aria-roledescription]"))
    }

    @Test func narrowWindowShrinkTheSlides() {
        #expect(text("stil.css").contains("grid-template-columns: minmax(0, 1fr)"))
    }

    @Test func controlsKnowsKeys() {
        let js = text("steuerung.js")
        for key in ["ArrowRight", "ArrowLeft", "PageDown", "Escape", "Home", "End"] {
            #expect(js.contains(key), "\(key)")
        }
        #expect(js.contains("no-js"))
    }

    @Test func withoutTargetANetwork() {
        // The SVG namespace in embedded symbols is an identifier, not a target – the browser loads nothing there.
        let all = (text("index.html") + text("stil.css") + text("steuerung.js"))
            .replacingOccurrences(of: "xmlns='http://www.w3.org/2000/svg'", with: "")
        #expect(!all.contains("http://"))
        #expect(!all.contains("https://cdn"))
    }
}
