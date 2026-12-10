import Foundation
import Testing
@testable import DevDeckCore

@Suite("Elemente")
struct ElementeTests {
    private let deck = Deck(sprache: "de", slides: [])

    @Test func katalogInGruppen() {
        #expect(FolienElement.gruppen == ["Text", "Medien", "Daten", "Bausteine", "Anordnung"])
        #expect(FolienElement.allCases.map(\.name) == [
            "Liste", "Nummerierte Liste", "Beschreibungsliste", "Zitat", "Bild", "Bild mit Bildunterschrift", "Video", "Tabelle", "Code-Block",
            "Balkendiagramm", "Donutdiagramm", "Kasten", "Callout", "Ablauf", "Gruppe", "Hierarchie", "Zyklus", "Matrix", "Pyramide", "Vergleich", "Spalten",
        ])
        #expect(FolienElement.allCases.filter(\.brauchtDialog) == [.bild, .bildMitUnterschrift, .video, .tabelle, .codeBlock, .callout])
    }

    @Test(arguments: FolienElement.allCases.filter { !$0.brauchtDialog })
    func direkteElementeOhneBefunde(_ element: FolienElement) {
        let html = element.html(in: deck)!
        let slide = Slide(id: "s", html: "<h2>T</h2>\n" + html)
        #expect(Regelwerk.standard.pruefe(slide).isEmpty, "\(element.name): \(Regelwerk.standard.pruefe(slide).map(\.meldung))")
        #expect(!html.isEmpty)
    }

    @Test func dialogElementeHabenKeinDirektesHTML() {
        for element in FolienElement.allCases where element.brauchtDialog {
            #expect(element.html(in: deck) == nil, "\(element.name)")
        }
    }

    @Test func markupDerElemente() {
        #expect(FolienElement.liste.html(in: deck)!.hasPrefix("<ul>"))
        #expect(FolienElement.nummerierteListe.html(in: deck)!.hasPrefix("<ol>"))
        #expect(FolienElement.zitat.html(in: deck)!.contains("<figure>\n  <blockquote>"))
        #expect(FolienElement.zitat.html(in: deck)!.contains("<figcaption>"))
        #expect(FolienElement.kasten.html(in: deck)!.hasPrefix(#"<div class="box">"#))
        #expect(FolienElement.ablauf.html(in: deck)!.hasPrefix(#"<ol class="flow-horizontal">"#))
        #expect(FolienElement.gruppe.html(in: deck)!.hasPrefix(#"<ul class="group-horizontal">"#))
        #expect(FolienElement.hierarchie.html(in: deck)!.hasPrefix(#"<ul class="hierarchy">"#))
        #expect(FolienElement.spalten.html(in: deck)!.hasPrefix(#"<div class="columns">"#))
    }

    @Test func jedesElementHatEineBeschreibung() {
        for element in FolienElement.allCases { #expect(!element.beschreibung.isEmpty, "\(element.name)") }
    }

    @Test func englischePlatzhalter() {
        #expect(FolienElement.liste.html(in: Deck(sprache: "en", slides: []))!.contains("First point"))
    }

    @Test func suche() {
        #expect(FolienElement.suche("tab") == [.tabelle])
        #expect(FolienElement.suche("table") == [.tabelle])
        #expect(FolienElement.suche("BILD") == [.bild, .bildMitUnterschrift])
        #expect(FolienElement.suche("code") == [.codeBlock])
        #expect(FolienElement.suche("") == FolienElement.allCases)
        #expect(FolienElement.suche("  ") == FolienElement.allCases)
        #expect(FolienElement.suche("xyz").isEmpty)
    }

    // MARK: Tabelle

    @Test func tabelleMitKopfzeileUndBeschriftung() {
        let html = FolienElement.tabelle(zeilen: 2, spalten: 3, beschriftung: "Ergebnisse & Ziele", kopfzeile: true, kopfspalte: false, in: deck)
        #expect(html.hasPrefix("<table>\n  <caption>Ergebnisse &amp; Ziele</caption>"))
        #expect(html.components(separatedBy: #"<th scope="col">"#).count == 4)
        #expect(html.components(separatedBy: "<tr>").count == 4)  // Kopfzeile + 2 Zeilen
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2>" + html)).isEmpty)
    }

    @Test func tabelleMitKopfspalte() {
        let html = FolienElement.tabelle(zeilen: 2, spalten: 2, beschriftung: "", kopfzeile: false, kopfspalte: true, in: deck)
        #expect(!html.contains("<caption>"))
        #expect(html.components(separatedBy: #"<th scope="row">"#).count == 3)
        // Ohne Beschriftung bleibt nur der Hinweis „Tabellen mit Namen“.
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2>" + html)).map(\.regel) == [.tabellenNamen])
    }

    @Test func tabelleGrenzen() {
        let html = FolienElement.tabelle(zeilen: 0, spalten: 50, beschriftung: "", kopfzeile: true, kopfspalte: false, in: deck)
        #expect(html.components(separatedBy: "<tr>").count == 3)  // mindestens 1 Zeile
        #expect(html.components(separatedBy: #"<th scope="col">"#).count == 11)  // höchstens 10 Spalten
    }

    // MARK: Bild

    @Test func bildMitUnterschrift() {
        var d = deck
        d.fuegeMediumHinzu(dateiname: "logo.png", daten: Data([1]))
        d.setzeTextalternative(Textalternative(text: "Logo"), fuerMedium: "logo.png")
        let html = FolienElement.bildMitUnterschrift(medium: "logo.png", unterschrift: "Unser <Logo>", in: d)
        #expect(html == "<figure>\n  <img src=\"medien/logo.png\" alt=\"Logo\">\n  <figcaption>Unser &lt;Logo&gt;</figcaption>\n</figure>")
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2>" + html)).isEmpty)
    }
}

@Suite("Einfügestelle")
struct EinfuegestelleTests {
    private let html = "<h2>Titel</h2>\n<div class=\"split-50-50\">\n  <div>\n    <p>Links</p>\n  </div>\n</div>"

    private func offset(von text: String, in quelle: String) -> Int {
        quelle.utf16.distance(from: quelle.startIndex, to: quelle.range(of: text)!.lowerBound)
    }

    @Test func ohneCursorAmEnde() {
        let e = Einfuegen.fuegeEin("<p>Neu</p>", in: html, cursor: nil)
        #expect(e.html == html + "\n<p>Neu</p>")
        #expect(e.cursor == (e.html as NSString).length)
    }

    @Test func anDerCursorstelleInEigenerZeileEingerueckt() {
        // Cursor am Ende der Zeile „    <p>Links</p>“
        let cursor = offset(von: "</p>", in: html) + 4
        let e = Einfuegen.fuegeEin("<ul>\n  <li>A</li>\n</ul>", in: html, cursor: cursor)
        #expect(e.html.contains("    <p>Links</p>\n    <ul>\n      <li>A</li>\n    </ul>\n  </div>"))
        #expect(e.cursor == offset(von: "\n  </div>", in: e.html))
    }

    @Test func cursorAmZeilenanfang() {
        let cursor = offset(von: "<div class=", in: html)
        let e = Einfuegen.fuegeEin("<p>Neu</p>", in: html, cursor: cursor)
        #expect(e.html.hasPrefix("<h2>Titel</h2>\n<p>Neu</p>\n<div class="))
    }

    @Test func cursorImTagKommtHinterDasTag() {
        let cursor = offset(von: "split-50-50", in: html) + 3
        let e = Einfuegen.fuegeEin("<p>Neu</p>", in: html, cursor: cursor)
        #expect(e.html.contains("<div class=\"split-50-50\">\n  <p>Neu</p>\n  <div>"))
    }

    @Test func cursorImCodeBlockKommtHinterDenBlock() {
        let code = "<h2>T</h2>\n<pre><code>let x = 1\nlet y = 2</code></pre>\n<p>Danach</p>"
        let cursor = offset(von: "let y", in: code)
        let e = Einfuegen.fuegeEin("<p>Neu</p>", in: code, cursor: cursor)
        #expect(e.html == "<h2>T</h2>\n<pre><code>let x = 1\nlet y = 2</code></pre>\n<p>Neu</p>\n<p>Danach</p>")
    }

    @Test func cursorAusserhalbWirdBegrenzt() {
        let e = Einfuegen.fuegeEin("<p>Neu</p>", in: "<h2>T</h2>", cursor: 999)
        #expect(e.html == "<h2>T</h2>\n<p>Neu</p>")
    }

    @Test func leereSlide() {
        let e = Einfuegen.fuegeEin("<p>Neu</p>", in: "", cursor: nil)
        #expect(e.html == "<p>Neu</p>")
        #expect(e.cursor == 10)
    }
}
