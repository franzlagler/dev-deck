import Foundation
import Testing
@testable import DevDeckCore

/// New rules on structure, images and links (ADR 0034).
@Suite("structure-rules")
struct StructureRulesTests {
    private func findings(_ html: String, rule: RuleID) -> [Finding] {
        Rules.standard.check(Slide(id: "a", html: "<h2>Titel</h2>" + html)).filter { $0.rule == rule }
    }

    // MARK: Paragraphs

    @Test func paragraphWithDoubleBreakIsAHint() {
        let b = findings("<p>eins<br><br>zwei</p>", rule: .paragraphs)
        #expect(b.count == 1 && b[0].step == .toCheck)
        #expect(findings("<p>eins<br>zwei</p>", rule: .paragraphs).isEmpty)
    }

    @Test func listMarkerAtStartAreNotMoreReported() {
        // Detection of „-“, „•“ and „1.“ is dropped: it produced false hits (dash, „2. Quartal“).
        for text in ["- eins", "• eins", "1. eins", "* eins", "2) eins", "– Zitatgeber"] {
            #expect(findings("<p>\(text)</p>", rule: .paragraphs).isEmpty, "\(text)")
        }
    }

    @Test func textInDivOrSpanIsAHint() {
        for html in ["<div>Ein Satz</div>", "<span>Ein Satz</span>", "<div><span>Ein Satz</span></div>", #"<div class="box">Text</div>"#] {
            let b = findings(html, rule: .paragraphs)
            #expect(b.count == 1 && b[0].step == .toCheck, "\(html)")
        }
        let div = findings("<div>Ein Satz</div>", rule: .paragraphs)
        #expect(div[0].message.contains("<div>") && div[0].message.contains("<p>"))
        // A nested hit is reported once, not per element.
        #expect(findings("<div>a <span>b</span> c</div>", rule: .paragraphs).count == 1)
        #expect(findings("<div>a</div><div>b</div>", rule: .paragraphs).count == 2)
    }

    @Test func textOnTopLayerIsAHint() {
        for html in ["Lose Zeile", #"<a href="https://example.org">Link ohne Absatz</a>"#, "<strong>Fett ohne Absatz</strong>"] {
            let b = findings(html, rule: .paragraphs)
            #expect(b.count == 1 && b[0].step == .toCheck, "\(html)")
        }
        #expect(findings("Lose Zeile", rule: .paragraphs)[0].message.contains("außerhalb"))
    }

    @Test func textInTextElementsIsInOrder() {
        let order = [
            "<p>Text</p>", "<div><p>Text</p></div>", "<p><span>Text</span> und <strong>mehr</strong> <a href=\"x\">Link</a></p>",
            "<ul><li>Eins</li><li><span>Zwei</span></li></ul>", "<ol><li>Eins</li></ol>",
            "<table><tr><th>A</th></tr><tr><td>1</td></tr></table>",
            #"<figure><img src="medien/a.png" alt="x"><figcaption>Unterschrift</figcaption></figure>"#,
            "<pre><code>let a = 1</code></pre>", "<blockquote>Zitat</blockquote>", "<hgroup><h2>T</h2><p>U</p></hgroup>",
            "<dl><dt>A</dt><dd>B</dd></dl>", "<div>  \n </div>", "<p>a</p>\n<p>b</p>",
            #"<svg viewBox="0 0 10 10"><title>Kreis</title><text x="0" y="5">A</text></svg>"#,
            #"<video src="medien/a.mp4" controls>Das Video lässt sich nicht abspielen</video>"#,
            "<style>p { color: red; }</style>",
        ]
        for html in order { #expect(findings(html, rule: .paragraphs).isEmpty, "\(html)") }
    }

    // MARK: Leere Elemente

    @Test func emptyParagraphsAreAHint() {
        #expect(findings("<p></p>", rule: .emptyElements).first?.step == .toCheck)
        #expect(findings("<p>&nbsp;</p>", rule: .emptyElements).count == 1)
        #expect(findings("<h3> </h3>", rule: .emptyElements).isEmpty)
        #expect(findings(#"<p><img src="medien/a.png" alt="Hund"></p>"#, rule: .emptyElements).isEmpty)
        #expect(findings("<p>Text</p>", rule: .emptyElements).isEmpty)
    }

    @Test func emptyHeadingsAreAViolation() {
        #expect(findings("<h3> </h3>", rule: .emptyHeadings).first?.step == .violation)
        #expect(findings("<h6></h6>", rule: .emptyHeadings).count == 1)
        #expect(findings("<h3>Text</h3>", rule: .emptyHeadings).isEmpty)
        #expect(findings("<p></p>", rule: .emptyHeadings).isEmpty)
    }

    @Test func aImageInTheHeadingNeedsATextAlternative() {
        // The alternative text is the content of the heading; without it the heading is empty for screen readers.
        #expect(findings(#"<h3><img src="medien/a.png" alt="Logo"></h3>"#, rule: .emptyHeadings).isEmpty)
        #expect(findings(#"<h3><img src="medien/a.png" alt=""></h3>"#, rule: .emptyHeadings).count == 1)
        #expect(findings(#"<h3><img src="medien/a.png" alt="  "></h3>"#, rule: .emptyHeadings).count == 1)
        #expect(findings(#"<h3><svg viewBox="0 0 4 4"><title>Logo</title></svg></h3>"#, rule: .emptyHeadings).isEmpty)
        #expect(findings(#"<h3><svg viewBox="0 0 4 4" aria-label="Logo"></svg></h3>"#, rule: .emptyHeadings).isEmpty)
        #expect(findings(#"<h3><svg viewBox="0 0 4 4"></svg></h3>"#, rule: .emptyHeadings).count == 1)
        // A video, audio or a frame yields no name.
        #expect(findings(#"<h3><video src="medien/a.mp4"></video></h3>"#, rule: .emptyHeadings).count == 1)
        // Text and image together: the text suffices.
        #expect(findings(#"<h3>Text <img src="medien/a.png" alt=""></h3>"#, rule: .emptyHeadings).isEmpty)
    }

    @Test func alsoAEmptySecondH2IsReported() {
        // A second, empty <h2> next to the title; Folientitel only counts headings with text and does not report it.
        let b = findings("<h2></h2>", rule: .emptyHeadings)
        #expect(b.count == 1 && b[0].step == .violation && b[0].message.contains("<h2>"))
        // If the only <h2> is empty, the rule Folientitel already reports it: no duplicate report.
        let withoutTitle = Rules.standard.check(Slide(id: "a", html: "<h2></h2>"))
        #expect(withoutTitle.contains { $0.rule == .slideTitle })
        #expect(!withoutTitle.contains { $0.rule == .emptyHeadings })
    }

    // MARK: Bausteine

    @Test func flowNeedsAOrderedList() {
        #expect(findings(#"<ul class="flow-horizontal"><li>a</li><li>b</li></ul>"#, rule: .buildingBlocks).count == 1)
        #expect(findings(#"<ol class="flow-horizontal"><li>a</li><li>b</li></ol>"#, rule: .buildingBlocks).isEmpty)
    }

    @Test func hierarchyNeedsASublist() {
        #expect(findings(#"<ul class="hierarchy"><li>a</li></ul>"#, rule: .buildingBlocks).count == 1)
        #expect(findings(#"<ul class="hierarchy"><li>a<ul><li>b</li></ul></li></ul>"#, rule: .buildingBlocks).isEmpty)
    }

    // MARK: Lesereihenfolge

    @Test func movedOrderIsToCheck() {
        for css in ["<style>.a { position: absolute; }</style>", "<style>.a { flex-direction: row-reverse; }</style>"] {
            #expect(findings(css, rule: .readingOrder).first?.step == .toCheck, "\(css)")
        }
        #expect(findings(#"<p style="order: 2">x</p>"#, rule: .readingOrder).count == 1)
        #expect(findings("<style>.a { color: inherit; }</style>", rule: .readingOrder).isEmpty)
    }

    // MARK: Quality of the alternative text

    @Test func weakTextAlternativeIsToCheck() {
        for alt in ["Bild von einem Hund", "Image of a dog", "foto.png", String(repeating: "wort ", count: 30)] {
            #expect(findings(#"<img src="medien/a.png" alt="\#(alt)">"#, rule: .textAlternativeQuality).first?.step == .toCheck, "\(alt)")
        }
        #expect(findings(#"<img src="medien/a.png" alt="Hund im Park">"#, rule: .textAlternativeQuality).isEmpty)
        #expect(findings(#"<img src="medien/a.png" alt="">"#, rule: .textAlternativeQuality).isEmpty)
    }

    // MARK: Bewegung

    @Test func blinkingIsAViolation() {
        #expect(findings("<blink>x</blink>", rule: .motion).count == 1)
    }
}
