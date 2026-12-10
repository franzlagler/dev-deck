import Foundation
import Testing
@testable import DevDeckCore

@Suite("Elements")
struct ElementsTests {
    private let deck = Deck(language: "de", slides: [])

    @Test func catalogInGroups() {
        #expect(SlidesElement.groups == ["Text", "Medien", "Daten", "Bausteine", "Anordnung"])
        #expect(SlidesElement.allCases.map(\.name) == [
            "Liste", "Nummerierte Liste", "Beschreibungsliste", "Zitat", "Bild", "Bild mit Bildunterschrift", "Video", "Tabelle", "Code-Block",
            "Balkendiagramm", "Donutdiagramm", "Kasten", "Callout", "Ablauf", "Gruppe", "Hierarchie", "Zyklus", "Matrix", "Pyramide", "Vergleich", "Spalten",
        ])
        #expect(SlidesElement.allCases.filter(\.needsDialog) == [.image, .imageWithCaption, .video, .table, .codeBlock, .callout])
    }

    @Test(arguments: SlidesElement.allCases.filter { !$0.needsDialog })
    func directElementsWithoutFindings(_ element: SlidesElement) {
        let html = element.html(in: deck)!
        let slide = Slide(id: "s", html: "<h2>T</h2>\n" + html)
        #expect(Rules.standard.check(slide).isEmpty, "\(element.name): \(Rules.standard.check(slide).map(\.message))")
        #expect(!html.isEmpty)
    }

    @Test func dialogElementsHaveNoDirectHTML() {
        for element in SlidesElement.allCases where element.needsDialog {
            #expect(element.html(in: deck) == nil, "\(element.name)")
        }
    }

    @Test func markupTheElements() {
        #expect(SlidesElement.list.html(in: deck)!.hasPrefix("<ul>"))
        #expect(SlidesElement.numberedList.html(in: deck)!.hasPrefix("<ol>"))
        #expect(SlidesElement.quote.html(in: deck)!.contains("<figure>\n  <blockquote>"))
        #expect(SlidesElement.quote.html(in: deck)!.contains("<figcaption>"))
        #expect(SlidesElement.box.html(in: deck)!.hasPrefix(#"<div class="box">"#))
        #expect(SlidesElement.flow.html(in: deck)!.hasPrefix(#"<ol class="flow-horizontal">"#))
        #expect(SlidesElement.group.html(in: deck)!.hasPrefix(#"<ul class="group-horizontal">"#))
        #expect(SlidesElement.hierarchy.html(in: deck)!.hasPrefix(#"<ul class="hierarchy">"#))
        #expect(SlidesElement.columns.html(in: deck)!.hasPrefix(#"<div class="columns">"#))
    }

    @Test func eachElementHasADescription() {
        for element in SlidesElement.allCases { #expect(!element.description.isEmpty, "\(element.name)") }
    }

    @Test func englishPlaceholder() {
        #expect(SlidesElement.list.html(in: Deck(language: "en", slides: []))!.contains("First point"))
    }

    @Test func search() {
        #expect(SlidesElement.search("tab") == [.table])
        #expect(SlidesElement.search("table") == [.table])
        #expect(SlidesElement.search("Image") == [.image, .imageWithCaption])
        #expect(SlidesElement.search("code") == [.codeBlock])
        #expect(SlidesElement.search("") == SlidesElement.allCases)
        #expect(SlidesElement.search("  ") == SlidesElement.allCases)
        #expect(SlidesElement.search("xyz").isEmpty)
    }

    // MARK: Table

    @Test func tableWithHeaderRowAndLabel() {
        let html = SlidesElement.table(lines: 2, columns: 3, label: "Ergebnisse & Ziele", headerRow: true, headerColumn: false, in: deck)
        #expect(html.hasPrefix("<table>\n  <caption>Ergebnisse &amp; Ziele</caption>"))
        #expect(html.components(separatedBy: #"<th scope="col">"#).count == 4)
        #expect(html.components(separatedBy: "<tr>").count == 4)  // header row + 2 rows
        #expect(Rules.standard.check(Slide(id: "s", html: "<h2>T</h2>" + html)).isEmpty)
    }

    @Test func tableWithHeaderColumn() {
        let html = SlidesElement.table(lines: 2, columns: 2, label: "", headerRow: false, headerColumn: true, in: deck)
        #expect(!html.contains("<caption>"))
        #expect(html.components(separatedBy: #"<th scope="row">"#).count == 3)
        // Without a label only the notice „Tabellen mit Namen“ remains.
        #expect(Rules.standard.check(Slide(id: "s", html: "<h2>T</h2>" + html)).map(\.rule) == [.tablesNames])
    }

    @Test func tableBounds() {
        let html = SlidesElement.table(lines: 0, columns: 50, label: "", headerRow: true, headerColumn: false, in: deck)
        #expect(html.components(separatedBy: "<tr>").count == 3)  // at least 1 row
        #expect(html.components(separatedBy: #"<th scope="col">"#).count == 11)  // at most 10 columns
    }

    // MARK: Image

    @Test func imageWithCaption() {
        var d = deck
        d.addMediumAdd(fileName: "logo.png", data: Data([1]))
        d.setTextAlternative(TextAlternative(text: "Logo"), forMedium: "logo.png")
        let html = SlidesElement.imageWithCaption(medium: "logo.png", caption: "Unser <Logo>", in: d)
        #expect(html == "<figure>\n  <img src=\"medien/logo.png\" alt=\"Logo\">\n  <figcaption>Unser &lt;Logo&gt;</figcaption>\n</figure>")
        #expect(Rules.standard.check(Slide(id: "s", html: "<h2>T</h2>" + html)).isEmpty)
    }
}

@Suite("Insertion point")
struct InsertionPointTests {
    private let html = "<h2>Titel</h2>\n<div class=\"split-50-50\">\n  <div>\n    <p>Links</p>\n  </div>\n</div>"

    private func offset(of text: String, in source: String) -> Int {
        source.utf16.distance(from: source.startIndex, to: source.range(of: text)!.lowerBound)
    }

    @Test func withoutCursorAtEnd() {
        let e = Insert.addA("<p>Neu</p>", in: html, cursor: nil)
        #expect(e.html == html + "\n<p>Neu</p>")
        #expect(e.cursor == (e.html as NSString).length)
    }

    @Test func anTheCursorPositionInOwnLineIndented() {
        // Cursor at the end of the line „    <p>Links</p>“
        let cursor = offset(of: "</p>", in: html) + 4
        let e = Insert.addA("<ul>\n  <li>A</li>\n</ul>", in: html, cursor: cursor)
        #expect(e.html.contains("    <p>Links</p>\n    <ul>\n      <li>A</li>\n    </ul>\n  </div>"))
        #expect(e.cursor == offset(of: "\n  </div>", in: e.html))
    }

    @Test func cursorAtLineStart() {
        let cursor = offset(of: "<div class=", in: html)
        let e = Insert.addA("<p>Neu</p>", in: html, cursor: cursor)
        #expect(e.html.hasPrefix("<h2>Titel</h2>\n<p>Neu</p>\n<div class="))
    }

    @Test func cursorInTagGoesBehindTheTag() {
        let cursor = offset(of: "split-50-50", in: html) + 3
        let e = Insert.addA("<p>Neu</p>", in: html, cursor: cursor)
        #expect(e.html.contains("<div class=\"split-50-50\">\n  <p>Neu</p>\n  <div>"))
    }

    @Test func cursorInCodeBlockGoesBehindTheBlock() {
        let code = "<h2>T</h2>\n<pre><code>let x = 1\nlet y = 2</code></pre>\n<p>Danach</p>"
        let cursor = offset(of: "let y", in: code)
        let e = Insert.addA("<p>Neu</p>", in: code, cursor: cursor)
        #expect(e.html == "<h2>T</h2>\n<pre><code>let x = 1\nlet y = 2</code></pre>\n<p>Neu</p>\n<p>Danach</p>")
    }

    @Test func cursorOutsideIsClamped() {
        let e = Insert.addA("<p>Neu</p>", in: "<h2>T</h2>", cursor: 999)
        #expect(e.html == "<h2>T</h2>\n<p>Neu</p>")
    }

    @Test func emptySlide() {
        let e = Insert.addA("<p>Neu</p>", in: "", cursor: nil)
        #expect(e.html == "<p>Neu</p>")
        #expect(e.cursor == 10)
    }
}
