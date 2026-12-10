import Testing
@testable import DevDeckCore

/// Dateiname, Zeilennummern und Diff bei Code-Blöcken.
@Suite("Code-Darstellung")
struct CodeDarstellungTests {
    private func hervorgehoben(_ html: String) -> String { CodeBlock.hebeHervor(in: html) }

    @Test func zeilennummernZerlegenInZeilen() {
        let h = hervorgehoben(#"<pre><code class="language-swift" data-line-numbers>let a = 1\nlet b = 2</code></pre>"#.replacingOccurrences(of: "\\n", with: "\n"))
        #expect(h.components(separatedBy: #"<span class="line">"#).count == 3)
    }

    @Test func diffMarkiertHinzugefuegteUndEntfernteZeilen() {
        let code = "<pre><code class=\"language-diff\">-alt\n+neu\n gleich</code></pre>"
        let h = hervorgehoben(code)
        #expect(h.contains(#"<span class="line diff-removed">"#))
        #expect(h.contains(#"<span class="line diff-added">"#))
        #expect(h.contains(#"<span class="line">"#))
    }

    @Test func diffBehaeltDieZeichenImText() {
        let h = hervorgehoben("<pre><code class=\"language-diff\">-alt\n+neu</code></pre>")
        #expect(h.contains("-alt") && h.contains("+neu"))
    }

    @Test func geruestStil() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains("pre[data-file]::before"))
        #expect(stil.contains("attr(data-file)"))
        #expect(stil.contains("counter-increment: zeile"))
        #expect(stil.contains(".line.diff-added"))
        #expect(stil.contains(".line.diff-removed"))
    }

    @Test func dateinameLiestAusDemAttribut() {
        #expect(CodeBlock.html(code: "x", sprache: "swift", datei: "Billing.swift").contains(#"<pre data-file="Billing.swift">"#))
        #expect(CodeBlock.html(code: "x", sprache: "swift", zeilennummern: true).contains("data-line-numbers"))
        #expect(CodeBlock.html(code: "x", sprache: nil, datei: "a\"<b").contains(#"data-file="a&quot;&lt;b""#))
    }
}
