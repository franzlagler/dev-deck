import Testing
@testable import DevDeckCore

@Suite("HTML parser")
struct HTMLParserTests {
    @Test func liestVerschachtelteElementeInDokumentreihenfolge() {
        let f = HTMLFragment("<h1>A</h1><div><h2>B</h2><p>C</p></div><h2>D</h2>")
        #expect(f.elemente("h2").map(\.normalisierterText) == ["B", "D"])
        #expect(f.alleElemente.map(\.name) == ["h1", "div", "h2", "p", "h2"])
    }

    @Test func behaeltSVGUndTitel() {
        let svg = HTMLFragment(#"<svg role="img"><title>Logo</title><circle r="4"/></svg>"#).elemente("svg")
        #expect(svg.count == 1)
        #expect(svg.first?.kinder("title").first?.normalisierterText == "Logo")
        #expect(svg.first?.kinder("circle").count == 1)
    }

    @Test func liestAttributeInAllenSchreibweisen() {
        let img = HTMLFragment(#"<IMG SRC="a.png" alt='Ein "Bild"' data-x=roh hidden>"#).elemente("img").first
        #expect(img?.attribut("src") == "a.png")
        #expect(img?.attribut("alt") == #"Ein "Bild""#)
        #expect(img?.attribut("data-x") == "roh")
        #expect(img?.attribut("hidden") == "")
        #expect(img?.attribut("title") == nil)
    }

    @Test func leeresAttributIstNichtFehlend() {
        let img = HTMLFragment(#"<img alt="">"#).elemente("img").first
        #expect(img?.attribut("alt") == "")
    }

    @Test func leereElementeSchliessenSichSelbst() {
        let f = HTMLFragment(#"<p>a<br>b<img src="x">c</p><p>d</p>"#)
        #expect(f.elemente("p").map(\.normalisierterText) == ["abc", "d"])
    }

    @Test func nichtGeschlosseneElementeWerdenBeimElternendeGeschlossen() {
        let f = HTMLFragment("<ul><li>a<li>b</ul><p>x</p>")
        #expect(f.elemente("p").count == 1)
        #expect(f.elemente("ul").first?.normalisierterText == "ab")
    }

    @Test func ueberzaehligeEndTagsWerdenIgnoriert() {
        let f = HTMLFragment("</div><h1>A</h1></span>")
        #expect(f.elemente("h1").map(\.normalisierterText) == ["A"])
    }

    @Test func styleInhaltWirdNichtAlsHTMLGelesen() {
        let f = HTMLFragment("<style>a > b { content: '<h1>'; }</style><p>x</p>")
        #expect(f.elemente("h1").isEmpty)
        #expect(f.elemente("style").first?.text.contains("a > b") == true)
    }

    @Test func kommentareWerdenUebersprungen() {
        let f = HTMLFragment("<!-- <h1>nein</h1> --><h1>ja</h1>")
        #expect(f.elemente("h1").map(\.normalisierterText) == ["ja"])
    }

    @Test func entitaetenWerdenDekodiert() {
        let f = HTMLFragment("<h1>&quot;A&quot; &amp; B &lt;3 &#65;&#x42;&nbsp;C</h1>")
        #expect(f.elemente("h1").first?.normalisierterText == "\"A\" & B <3 AB C")
    }

    @Test func einzelnesKleinerzeichenIstText() {
        let f = HTMLFragment("<p>a < b</p>")
        #expect(f.elemente("p").first?.normalisierterText == "a < b")
    }

    @Test func nachfahrenEinesElements() {
        let tabelle = HTMLFragment("<table><tr><th>N</th></tr><tr><td>A</td></tr></table>").elemente("table").first
        #expect(tabelle?.nachfahren("th").count == 1)
        #expect(tabelle?.nachfahren("td").count == 1)
    }
}
