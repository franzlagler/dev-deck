import Testing
@testable import DevDeckCore

@Suite("HTML parser")
struct HTMLParserTests {
    @Test func readsNestedElementsInDocumentOrder() {
        let f = HTMLFragment("<h1>A</h1><div><h2>B</h2><p>C</p></div><h2>D</h2>")
        #expect(f.elements("h2").map(\.normalizedText) == ["B", "D"])
        #expect(f.allElements.map(\.name) == ["h1", "div", "h2", "p", "h2"])
    }

    @Test func keepsSVGAndTitle() {
        let svg = HTMLFragment(#"<svg role="img"><title>Logo</title><circle r="4"/></svg>"#).elements("svg")
        #expect(svg.count == 1)
        #expect(svg.first?.children("title").first?.normalizedText == "Logo")
        #expect(svg.first?.children("circle").count == 1)
    }

    @Test func readsAttributeInAllNotations() {
        let img = HTMLFragment(#"<IMG SRC="a.png" alt='Ein "Bild"' data-x=roh hidden>"#).elements("img").first
        #expect(img?.attribute("src") == "a.png")
        #expect(img?.attribute("alt") == #"Ein "Bild""#)
        #expect(img?.attribute("data-x") == "raw")
        #expect(img?.attribute("hidden") == "")
        #expect(img?.attribute("title") == nil)
    }

    @Test func emptyAttributeIsNotMissing() {
        let img = HTMLFragment(#"<img alt="">"#).elements("img").first
        #expect(img?.attribute("alt") == "")
    }

    @Test func emptyElementsCloseItselfThemselves() {
        let f = HTMLFragment(#"<p>a<br>b<img src="x">c</p><p>d</p>"#)
        #expect(f.elements("p").map(\.normalizedText) == ["abc", "d"])
    }

    @Test func notClosedElementsAreOnParentEndClosed() {
        let f = HTMLFragment("<ul><li>a<li>b</ul><p>x</p>")
        #expect(f.elements("p").count == 1)
        #expect(f.elements("ul").first?.normalizedText == "from")
    }

    @Test func superfluousEndTagsAreIgnored() {
        let f = HTMLFragment("</div><h1>A</h1></span>")
        #expect(f.elements("h1").map(\.normalizedText) == ["A"])
    }

    @Test func styleContentIsNotAsHTMLRead() {
        let f = HTMLFragment("<style>a > b { content: '<h1>'; }</style><p>x</p>")
        #expect(f.elements("h1").isEmpty)
        #expect(f.elements("style").first?.text.contains("a > b") == true)
    }

    @Test func commentsAreSkipped() {
        let f = HTMLFragment("<!-- <h1>nein</h1> --><h1>ja</h1>")
        #expect(f.elements("h1").map(\.normalizedText) == ["yes"])
    }

    @Test func entitiesAreDecoded() {
        let f = HTMLFragment("<h1>&quot;A&quot; &amp; B &lt;3 &#65;&#x42;&nbsp;C</h1>")
        #expect(f.elements("h1").first?.normalizedText == "\"A\" & B <3 AB C")
    }

    @Test func singleLessThanSignIsText() {
        let f = HTMLFragment("<p>a < b</p>")
        #expect(f.elements("p").first?.normalizedText == "a < b")
    }

    @Test func descendantsAElements() {
        let table = HTMLFragment("<table><tr><th>N</th></tr><tr><td>A</td></tr></table>").elements("table").first
        #expect(table?.descendants("th").count == 1)
        #expect(table?.descendants("td").count == 1)
    }
}
