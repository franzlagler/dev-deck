import Foundation
import Testing
@testable import DevDeckCore

@Suite("HTML splitting for the editor")
struct HTMLEditorDecompositionTests {
    /// Returns (class, text range) in order.
    private func places(_ text: String) -> [(String, String)] {
        let ns = text as NSString
        return HTMLEditorDecomposition.ranges(for: text).map { ($0.className, ns.substring(with: $0.range)) }
    }

    private func contains(_ text: String, _ className: String, _ place: String) -> Bool {
        places(text).contains { $0.0 == className && $0.1 == place }
    }

    @Test func halfFinishedTagIsImmediatelyDetected() {
        #expect(contains("<h2", "hljs-tag", "<"))
        #expect(contains("<h2", "hljs-name", "h2"))
        #expect(contains("<", "hljs-tag", "<"))
    }

    @Test func singleLessThanSignIsImmediatelyColored() {
        #expect(contains("<p>x</p>\n<\n<p>y</p>", "hljs-tag", "<"))
        #expect(places("<\n").first.map { $0 == ("hljs-tag", "<") } == true)
        #expect(places("<<p>").first.map { $0 == ("hljs-tag", "<") } == true)
        #expect(contains("<<p>", "hljs-name", "p"))
        #expect(places("x<").contains { $0 == ("hljs-tag", "<") })
    }

    @Test func attributeWithoutClosingBracket() {
        let text = #"<p class="gross" id"#
        #expect(contains(text, "hljs-attr", "class"))
        #expect(contains(text, "hljs-string", #""gross""#))
        #expect(contains(text, "hljs-attr", "id"))
    }

    @Test func openValueSufficesToLineEnd() {
        let text = "<a href=\"https://exa\nweiter"
        #expect(contains(text, "hljs-string", "\"https://exa"))
        #expect(!places(text).contains { $0.1.contains("next") })
    }

    @Test func completeTag() {
        let text = #"<img src="medien/a.png" alt="A"/>"#
        #expect(contains(text, "hljs-name", "img"))
        #expect(contains(text, "hljs-attr", "alt"))
        #expect(contains(text, "hljs-tag", "/>"))
    }

    @Test func closingTag() {
        #expect(contains("</p>", "hljs-tag", "</"))
        #expect(contains("</p>", "hljs-name", "p"))
        #expect(contains("</p>", "hljs-tag", ">"))
    }

    @Test func textBetweenTagsStaysUncolored() {
        #expect(!places("<p>Hallo Welt</p>").contains { $0.1.contains("Hallo") })
    }

    @Test func openCommentSufficesToToTheEnd() {
        #expect(contains("<p>x</p><!-- noch offen\n<b>", "hljs-comment", "<!-- noch offen\n<b>"))
        #expect(contains("<!-- zu --><p>", "hljs-comment", "<!-- zu -->"))
        #expect(contains("<!-- zu --><p>", "hljs-name", "p"))
    }

    @Test func entities() {
        #expect(contains("a &lt; b &amp;&#8212;", "hljs-number", "&lt;"))
        #expect(contains("a &lt; b &amp;&#8212;", "hljs-number", "&#8212;"))
    }

    @Test func doctype() {
        #expect(contains("<!doctype html>", "hljs-meta", "<!doctype html>"))
    }

    @Test func lessThanSignInTextIsNoTag() {
        #expect(!places("a < b").contains { $0.0 == "hljs-name" })
    }

    @Test func styleContentIsAsCSSColored() {
        let text = "<style>p { color: var(--color-text); }</style>"
        #expect(contains(text, "hljs-name", "style"))
        #expect(places(text).contains { $0.0 == "hljs-attribute" && $0.1 == "color" })
        #expect(contains(text, "hljs-name", "style") && places(text).filter { $0.0 == "hljs-name" }.count == 2)
    }

    @Test func openStyleBlockIsToToTheEndAsCSSColored() {
        let text = "<style>p { color: red"
        #expect(places(text).contains { $0.0 == "hljs-attribute" && $0.1 == "color" })
    }

    @Test func rangesAreValidAtUmlautsAndEmoji() {
        let text = "<p title=\"Größe 🎉\">Ä</p><"
        let ns = text as NSString
        #expect(HTMLEditorDecomposition.ranges(for: text).allSatisfy { NSMaxRange($0.range) <= ns.length && $0.range.length > 0 })
        #expect(contains(text, "hljs-string", "\"Größe 🎉\""))
    }
}
