import Foundation
import Testing
@testable import DevDeckCore

/// Indentation in the HTML editor: two spaces per level. `|` marks the cursor, `[` … `]` a selection.
@Suite("Indentation in the HTML editor")
struct IndentationTests {
    /// Splits a spec with `|` or `[` `]` into text and selection.
    private func preset(_ s: String) -> (String, NSRange) {
        var text = s as NSString
        if text.range(of: "|").location != NSNotFound {
            let place = text.range(of: "|").location
            return (text.replacingCharacters(in: NSRange(location: place, length: 1), with: ""), NSRange(location: place, length: 0))
        }
        let start = text.range(of: "[").location
        text = text.replacingCharacters(in: NSRange(location: start, length: 1), with: "") as NSString
        let end = text.range(of: "]").location
        text = text.replacingCharacters(in: NSRange(location: end, length: 1), with: "") as NSString
        return (text as String, NSRange(location: start, length: end - start))
    }

    /// Applies an edit and writes the result back with `|` or `[` `]`.
    private func result(_ text: String, _ b: Indentation.Editing?) -> String? {
        guard let b else { return nil }
        let new = (text as NSString).replacingCharacters(in: b.range, with: b.replacement) as NSString
        if b.selection.length == 0 {
            return new.replacingCharacters(in: b.selection, with: "|")
        }
        let withEnd = new.replacingCharacters(in: NSRange(location: NSMaxRange(b.selection), length: 0), with: "]") as NSString
        return withEnd.replacingCharacters(in: NSRange(location: b.selection.location, length: 0), with: "[")
    }

    private func newLine(_ s: String) -> String? {
        let (text, selection) = preset(s)
        return result(text, Indentation.lineBreak(in: text, selection: selection))
    }

    // MARK: Line break

    /// Return inserts only a line break: no carried-over indentation, no level after a tag, no splitting.
    /// Indentation is done with Tab or the „HTML einrücken“ button.
    @Test func returnSetsOnlyALineBreak() {
        #expect(newLine("<ul>\n  <li>Eins</li>|") == "<ul>\n  <li>Eins</li>\n|")
        #expect(newLine("<p>Text|</p>") == "<p>Text\n|</p>")
        #expect(newLine("<ul>|") == "<ul>\n|")
        #expect(newLine(#"  <div class="columns">|"#) == "  <div class=\"columns\">\n|")
        #expect(newLine("<div>|</div>") == "<div>\n|</div>")
        #expect(newLine("  <ul>|</ul>") == "  <ul>\n|</ul>")
    }

    @Test func inCodeBlockAlsoOnly() {
        #expect(newLine(#"<pre><code class="language-xml">&lt;div&gt;|"#) == "<pre><code class=\"language-xml\">&lt;div&gt;\n|")
        #expect(newLine("<pre><code>func a() {\n    let b = 1|") == "<pre><code>func a() {\n    let b = 1\n|")
        #expect(newLine("<pre><code><span>|</span>") == "<pre><code><span>\n|</span>")
    }

    @Test func replacesTheSelection() {
        #expect(newLine("<ul>[weg]") == "<ul>\n|")
    }

    // MARK: Tab and Shift-Tab

    private func tab(_ s: String) -> String? {
        let (text, selection) = preset(s)
        return result(text, Indentation.indent(in: text, selection: selection))
    }

    private func shiftTab(_ s: String) -> String? {
        let (text, selection) = preset(s)
        return result(text, Indentation.outdent(in: text, selection: selection))
    }

    @Test func tabWithoutSelectionInsertsALayerA() {
        #expect(tab("<p>|</p>") == "<p>  |</p>")
    }

    @Test func tabMovesAllLinesTheSelectionA() {
        #expect(tab("<ul>\n[<li>A</li>\n<li>B</li>]\n</ul>") == "<ul>\n[  <li>A</li>\n  <li>B</li>]\n</ul>")
        // A selection within a line also indents the line, instead of replacing text.
        #expect(tab("<p>[Text]</p>") == "  <p>[Text]</p>")
    }

    @Test func lineByTheSelectionEndAtLineStartStays() {
        #expect(tab("[<li>A</li>\n]<li>B</li>") == "[  <li>A</li>\n]<li>B</li>")
    }

    @Test func emptyLinesRemainEmpty() {
        #expect(tab("[<p>A</p>\n\n<p>B</p>]") == "[  <p>A</p>\n\n  <p>B</p>]")
        #expect(tab("<p>A</p>\n[\n]") == nil)
    }

    @Test func shiftTabMovesFrom() {
        #expect(shiftTab("<ul>\n  [<li>A</li>\n    <li>B</li>]\n</ul>") == "<ul>\n[<li>A</li>\n  <li>B</li>]\n</ul>")
        #expect(shiftTab("    <p>|Text</p>") == "  <p>|Text</p>")
        #expect(shiftTab(" <p>|A</p>") == "<p>|A</p>")
        #expect(shiftTab("\t<p>|A</p>") == "<p>|A</p>")
    }

    @Test func shiftTabWithoutIndentationChangesNothing() {
        #expect(shiftTab("<p>|A</p>") == nil)
    }

    // MARK: Closing tag

    private func type(_ character: String, _ s: String) -> String? {
        let (text, selection) = preset(s)
        return result(text, Indentation.input(character, in: text, selection: selection))
    }

    @Test func closingTagMovesALayerFrom() {
        #expect(type("/", "<ul>\n  <li>A</li>\n  <|") == "<ul>\n  <li>A</li>\n</|")
    }

    @Test func otherwiseStaysTheInputUnchanged() {
        #expect(type("/", "<ul>\n  <li>A<|") == nil)
        #expect(type("/", "<|") == nil)
        #expect(type("a", "  <|") == nil)
        #expect(type("/", "<pre><code>\n  <|") == nil)
    }
}
