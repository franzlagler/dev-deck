import Testing
@testable import DevDeckCore

/// File name, line numbers and diff for code blocks.
@Suite("Code display")
struct CodeDisplayTests {
    private func highlighted(_ html: String) -> String { CodeBlock.highlightHighlight(in: html) }

    @Test func lineNumbersSplitInLines() {
        let h = highlighted(#"<pre><code class="language-swift" data-line-numbers>let a = 1\nlet b = 2</code></pre>"#.replacingOccurrences(of: "\\n", with: "\n"))
        #expect(h.components(separatedBy: #"<span class="line">"#).count == 3)
    }

    @Test func diffMarksAddedAndRemovedLines() {
        let code = "<pre><code class=\"language-diff\">-alt\n+neu\n gleich</code></pre>"
        let h = highlighted(code)
        #expect(h.contains(#"<span class="line diff-removed">"#))
        #expect(h.contains(#"<span class="line diff-added">"#))
        #expect(h.contains(#"<span class="line">"#))
    }

    @Test func diffKeepsTheCharacterInText() {
        let h = highlighted("<pre><code class=\"language-diff\">-alt\n+neu</code></pre>")
        #expect(h.contains("-alt") && h.contains("+neu"))
    }

    @Test func scaffoldStyle() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains("pre[data-file]::before"))
        #expect(style.contains("attr(data-file)"))
        #expect(style.contains("counter-increment: zeile"))
        #expect(style.contains(".line.diff-added"))
        #expect(style.contains(".line.diff-removed"))
    }

    @Test func fileNameReadsFromTheAttribute() {
        #expect(CodeBlock.html(code: "x", language: "swift", file: "Billing.swift").contains(#"<pre data-file="Billing.swift">"#))
        #expect(CodeBlock.html(code: "x", language: "swift", lineNumbers: true).contains("data-line-numbers"))
        #expect(CodeBlock.html(code: "x", language: nil, file: "a\"<b").contains(#"data-file="a&quot;&lt;b""#))
    }
}
