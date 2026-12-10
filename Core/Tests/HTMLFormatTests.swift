import Foundation
import Testing
@testable import DevDeckCore

/// The button in the HTML field only indents: it changes only the whitespace at the start of the line (ADR 0036).
@Suite("Indent HTML")
struct HTMLFormatTests {
    private func f(_ text: String) -> String { HTMLFormat.einruecken(text) }

    @Test func verschachtelteElementeRuckenEin() {
        #expect(f("<div>\n<p>a</p>\n</div>") == "<div>\n  <p>a</p>\n</div>")
        #expect(f("<ul>\n<li>a</li>\n<li>b</li>\n</ul>") == "<ul>\n  <li>a</li>\n  <li>b</li>\n</ul>")
        #expect(f("<div>\n<ul>\n<li>a</li>\n</ul>\n</div>") == "<div>\n  <ul>\n    <li>a</li>\n  </ul>\n</div>")
    }

    @Test func falscheEinrueckungWirdKorrigiert() {
        #expect(f("      <div>\n\t\t<p>a</p>\n   </div>") == "<div>\n  <p>a</p>\n</div>")
    }

    @Test func leereElementeRuckenNichtEin() {
        #expect(f("<p>a<br>\nb</p>\n<img src=\"a.png\" alt=\"x\">\n<p>c</p>") == "<p>a<br>\n  b</p>\n<img src=\"a.png\" alt=\"x\">\n<p>c</p>")
        #expect(f("<div>\n<br/>\n<hr>\n</div>") == "<div>\n  <br/>\n  <hr>\n</div>")
    }

    @Test func schliessendesTagAmZeilenanfangRueckt() {
        #expect(f("<div><p>\ntext\n</p></div>") == "<div><p>\n    text\n</p></div>")
    }

    @Test func codeBloeckeBleibenWieSie() {
        let code = "<div>\n<pre><code>if x {\n    tief\n}\n</code></pre>\n</div>"
        #expect(f(code) == "<div>\n  <pre><code>if x {\n    tief\n}\n</code></pre>\n</div>")
    }

    @Test func styleUndScriptBleibenWieSie() {
        let html = "<div>\n<style>\n.a {\n      color: red;\n}\n</style>\n</div>"
        #expect(f(html) == "<div>\n  <style>\n.a {\n      color: red;\n}\n  </style>\n</div>")
    }

    @Test func tagMitAttributenUeberMehrereZeilen() {
        let html = "<div>\n<a href=\"x\"\n   class=\"y\">Text</a>\n</div>"
        #expect(f(html) == "<div>\n  <a href=\"x\"\n   class=\"y\">Text</a>\n</div>")
    }

    @Test func offeneListenpunkteSchliessenSich() {
        #expect(f("<ul>\n<li>a\n<li>b\n</ul>\n<p>c</p>") == "<ul>\n  <li>a\n  <li>b\n</ul>\n<p>c</p>")
    }

    @Test func kommentareUndLeerzeilen() {
        #expect(f("<div>\n<!-- <p> -->\n\n<p>a</p>\n</div>") == "<div>\n  <!-- <p> -->\n\n  <p>a</p>\n</div>")
    }

    @Test func nurLeerraumAmZeilenanfangAendertSich() {
        let html = """
        <hgroup>
        <h2>Titel</h2>
              <p>Untertitel</p>
        </hgroup>
        <table><tr>
        <td>1</td></tr>
        </table>
        <pre><code class="language-swift">let a = 1
          let b = 2</code></pre>
        """
        let neu = f(html)
        func inhalt(_ s: String) -> [String] { s.split(separator: "\n", omittingEmptySubsequences: false).map { $0.drop { $0 == " " || $0 == "\t" }.description } }
        // Line by line the same content; only the indentation before it differs (except in <pre>, where everything stays).
        #expect(inhalt(neu) == inhalt(html))
        #expect(neu.split(separator: "\n").count == html.split(separator: "\n").count)
    }

    @Test func wiederholbar() {
        let html = "<div>\n<ul>\n<li>a\n<li>b</li>\n</ul>\n<pre><code>x\n  y</code></pre>\n</div>\n<!-- c -->\n<p>\ntext\n</p>"
        #expect(f(f(html)) == f(html))
    }

    @Test func leererTextBleibtLeer() {
        #expect(f("") == "")
        #expect(f("text") == "text")
    }
}
