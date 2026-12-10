import Testing
@testable import DevDeckCore

@Suite("Code blocks in the scaffold")
struct CodeBlockScaffoldTests {
    private func document(_ html: String) -> String {
        let deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>T</h2>" + html)])
        return SlidesScaffold.document(for: deck.slides[0], in: deck)
    }

    @Test func codeWithLanguageIsOnDisplayColorized() {
        let html = document(#"<pre><code class="language-swift">let x = 1</code></pre>"#)
        #expect(html.contains(#"<span class="hljs-keyword">let</span>"#))
    }

    @Test func slideThemselvesStaysUnchanged() {
        let slide = Slide(id: "a", html: #"<h2>T</h2><pre><code class="language-swift">let x = 1</code></pre>"#)
        _ = SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide]))
        #expect(!slide.html.contains("hljs"))
    }

    @Test func maskedCodeStaysMasked() {
        let html = document(#"<pre><code class="language-swift">let a: Array&lt;Int&gt; = []</code></pre>"#)
        #expect(html.contains("&lt;"))
        #expect(!html.contains("Array<Int>"))
    }

    @Test func withoutLanguageStaysCodeUnchanged() {
        let html = document("<pre><code>let x = 1</code></pre>")
        #expect(html.contains("<pre><code>let x = 1</code></pre>"))
    }

    @Test func unknownLanguageStaysUnchanged() {
        let html = document(#"<pre><code class="language-klingonisch">qapla'</code></pre>"#)
        #expect(html.contains("qapla'"))
        #expect(!html.contains("<span class=\"hljs-"))
    }

    @Test func codeWithOwnMarkupIsNotTouched() {
        let html = document(#"<pre><code class="language-swift">let <mark>x</mark> = 1</code></pre>"#)
        #expect(html.contains("<mark>x</mark>"))
    }

    @Test func syntaxColorsComeFromTokens() {
        let html = document("")
        #expect(html.contains(".hljs-keyword"))
        #expect(html.contains("var(--syntax-keyword)"))
        #expect(html.contains("var(--syntax-comment)"))
        #expect(html.contains("font-style: italic"))
    }
}

@Suite("Code block building block")
struct CodeBlockBuildingBlockTests {
    @Test func maskedCodeAndSetsLanguage() {
        let block = CodeBlock.html(code: "if a < b && c > d {}", language: "swift")
        #expect(block == #"<pre><code class="language-swift">if a &lt; b &amp;&amp; c &gt; d {}</code></pre>"#)
    }

    @Test func withoutLanguage() {
        #expect(CodeBlock.html(code: "x", language: nil) == "<pre><code>x</code></pre>")
    }

    @Test func insertedBlockGeneratesNoFinding() {
        let slide = Slide(id: "a", html: "<h2>T</h2>" + CodeBlock.html(code: "<div class=\"x\">", language: "html"))
        #expect(Rules.standard.check(slide).isEmpty)
    }
}

@Suite("Code block building block with steps")
struct CodeBlockStepsTests {
    @Test func stepsAreAsAttributeWritten() {
        let block = CodeBlock.html(code: "a\nb\nc", language: "swift", steps: [[1], [2, 3]])
        #expect(block == #"<pre><code class="language-swift" data-steps="1 | 2-3">a"# + "\nb\nc</code></pre>")
    }

    @Test func withoutStepsNoAttribute() {
        #expect(!CodeBlock.html(code: "a", language: "swift", steps: []).contains("data-steps"))
    }

    @Test func writtenStepsAreReadable() {
        let slide = Slide(id: "s", html: "<h2>T</h2>" + CodeBlock.html(code: "a\nb", language: nil, steps: [[2], [1, 2]]))
        #expect(CodeSteps.steps(in: slide).map(\.lines) == [[2], [1, 2]])
        #expect(CodeSteps.error(in: slide).isEmpty)
    }
}
