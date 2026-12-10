import Testing
@testable import DevDeckCore

@Suite("Code blocks in the scaffold")
struct CodeBlockGeruestTests {
    private func dokument(_ html: String) -> String {
        let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>T</h2>" + html)])
        return FolienGeruest.dokument(fuer: deck.slides[0], in: deck)
    }

    @Test func codeMitSpracheWirdBeimAnzeigenEingefaerbt() {
        let html = dokument(#"<pre><code class="language-swift">let x = 1</code></pre>"#)
        #expect(html.contains(#"<span class="hljs-keyword">let</span>"#))
    }

    @Test func slideSelbstBleibtUnveraendert() {
        let slide = Slide(id: "a", html: #"<h2>T</h2><pre><code class="language-swift">let x = 1</code></pre>"#)
        _ = FolienGeruest.dokument(fuer: slide, in: Deck(sprache: "de", slides: [slide]))
        #expect(!slide.html.contains("hljs"))
    }

    @Test func maskierterCodeBleibtMaskiert() {
        let html = dokument(#"<pre><code class="language-swift">let a: Array&lt;Int&gt; = []</code></pre>"#)
        #expect(html.contains("&lt;"))
        #expect(!html.contains("Array<Int>"))
    }

    @Test func ohneSpracheBleibtCodeUnveraendert() {
        let html = dokument("<pre><code>let x = 1</code></pre>")
        #expect(html.contains("<pre><code>let x = 1</code></pre>"))
    }

    @Test func unbekannteSpracheBleibtUnveraendert() {
        let html = dokument(#"<pre><code class="language-klingonisch">qapla'</code></pre>"#)
        #expect(html.contains("qapla'"))
        #expect(!html.contains("<span class=\"hljs-"))
    }

    @Test func codeMitEigenemMarkupWirdNichtAngetastet() {
        let html = dokument(#"<pre><code class="language-swift">let <mark>x</mark> = 1</code></pre>"#)
        #expect(html.contains("<mark>x</mark>"))
    }

    @Test func syntaxFarbenKommenAusTokens() {
        let html = dokument("")
        #expect(html.contains(".hljs-keyword"))
        #expect(html.contains("var(--syntax-keyword)"))
        #expect(html.contains("var(--syntax-comment)"))
        #expect(html.contains("font-style: italic"))
    }
}

@Suite("Code block Baustein")
struct CodeBlockBausteinTests {
    @Test func maskiertCodeUndSetztSprache() {
        let block = CodeBlock.html(code: "if a < b && c > d {}", sprache: "swift")
        #expect(block == #"<pre><code class="language-swift">if a &lt; b &amp;&amp; c &gt; d {}</code></pre>"#)
    }

    @Test func ohneSprache() {
        #expect(CodeBlock.html(code: "x", sprache: nil) == "<pre><code>x</code></pre>")
    }

    @Test func eingefuegterBlockErzeugtKeinenBefund() {
        let slide = Slide(id: "a", html: "<h2>T</h2>" + CodeBlock.html(code: "<div class=\"x\">", sprache: "html"))
        #expect(Regelwerk.standard.pruefe(slide).isEmpty)
    }
}

@Suite("Code block Baustein with steps")
struct CodeBlockSchritteTests {
    @Test func schritteWerdenAlsAttributGeschrieben() {
        let block = CodeBlock.html(code: "a\nb\nc", sprache: "swift", schritte: [[1], [2, 3]])
        #expect(block == #"<pre><code class="language-swift" data-steps="1 | 2-3">a"# + "\nb\nc</code></pre>")
    }

    @Test func ohneSchritteKeinAttribut() {
        #expect(!CodeBlock.html(code: "a", sprache: "swift", schritte: []).contains("data-steps"))
    }

    @Test func geschriebeneSchritteSindLesbar() {
        let slide = Slide(id: "s", html: "<h2>T</h2>" + CodeBlock.html(code: "a\nb", sprache: nil, schritte: [[2], [1, 2]]))
        #expect(CodeSchritte.schritte(in: slide).map(\.zeilen) == [[2], [1, 2]])
        #expect(CodeSchritte.fehler(in: slide).isEmpty)
    }
}
