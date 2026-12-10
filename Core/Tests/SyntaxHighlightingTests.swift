import Foundation
import Testing
@testable import DevDeckCore

@Suite("Syntaxhervorhebung")
struct SyntaxHighlightingTests {
    let highlighting = SyntaxHighlighting.shared

    @Test func swiftIsColorized() throws {
        let html = try #require(highlighting.html(for: "let x = 42 // Antwort", language: "swift"))
        #expect(html.contains(#"<span class="hljs-keyword">let</span>"#))
        #expect(html.contains(#"<span class="hljs-number">42</span>"#))
        #expect(html.contains(#"<span class="hljs-comment">// Antwort</span>"#))
    }

    @Test func specialCharactersAreMasked() throws {
        let html = try #require(highlighting.html(for: "let a: Array<Int> = [] // a < b && c", language: "swift"))
        #expect(html.contains("&lt;"))
        #expect(!html.contains("<Int>"))
    }

    @Test func textStaysCompletelyPreserved() throws {
        let code = "func gruss(_ name: String) -> String {\n    return \"Hallo, \\(name)!\" // <b>\n}"
        let html = try #require(highlighting.html(for: code, language: "swift"))
        #expect(HTMLFragment(html).root.text == code)
    }

    @Test func unknownLanguageReturnsNil() {
        #expect(highlighting.html(for: "x", language: "klingonisch") == nil)
    }

    @Test func languageCodesAreDetected() {
        #expect(highlighting.knows("ts"))
        #expect(highlighting.knows("html"))
        #expect(highlighting.knows("swift"))
        #expect(!highlighting.knows("klingonisch"))
    }

    @Test func languageListContainsCommonLanguages() {
        let languages = highlighting.languages
        for s in ["swift", "typescript", "python", "kotlin", "xml", "css", "json", "bash", "sql", "rust", "go"] {
            #expect(languages.contains(s), "\(s)")
        }
    }

    @Test func concurrentCallsAreSafe() async {
        await withTaskGroup(of: Bool.self) { group in
            for i in 0..<20 {
                group.addTask { SyntaxHighlighting.shared.html(for: "let x\(i) = \(i)", language: "swift") != nil }
            }
            for await ok in group { #expect(ok) }
        }
    }
}

@Suite("Hervorhebungsbereiche für den HTML-Editor")
struct HighlightRangesTests {
    @Test func rangesHitTheCorrectTextPassages() {
        let text = #"<p class="x">Größe &lt;</p>"#
        let ranges = SyntaxHighlighting.shared.ranges(for: text, language: "xml")
        let ns = text as NSString
        func places(_ className: String) -> [String] {
            ranges.filter { $0.className == className }.map { ns.substring(with: $0.range) }
        }
        #expect(places("hljs-name").contains("p"))
        #expect(places("hljs-attr") == ["class"])
        #expect(places("hljs-string") == [#""x""#])
    }

    @Test func rangesRemainAtUmlautsAndEmojiCorrect() {
        let text = "<!-- 🎉 Größe --><b>x</b>"
        let ranges = SyntaxHighlighting.shared.ranges(for: text, language: "xml")
        let ns = text as NSString
        #expect(ranges.contains { $0.className == "hljs-comment" && ns.substring(with: $0.range) == "<!-- 🎉 Größe -->" })
        #expect(ranges.allSatisfy { NSMaxRange($0.range) <= ns.length })
    }

    @Test func unknownLanguageReturnsNoRanges() {
        #expect(SyntaxHighlighting.shared.ranges(for: "x", language: "klingonisch").isEmpty)
    }
}
