import Foundation
import Testing
@testable import DevDeckCore

@Suite("Visueller Export")
struct VisuellerExportTests {
    /// Folie 1 ohne Schritte, Folie 2 mit zwei Code-Schritten, Folie 3 ohne.
    private let deck = Deck(sprache: "de", slides: [
        Slide(id: "a", html: "<h2>Start</h2>"),
        Slide(id: "b", html: "<h2>Code</h2><pre><code data-steps=\"1 | 2\">x\ny</code></pre>"),
        Slide(id: "c", html: "<h2>Ende</h2>"),
    ])

    @Test func standardOptionen() {
        let optionen = VisuellerExport.Optionen()
        #expect(optionen.seiteProSchritt == false)
        #expect(optionen.mitNotizen == false)
        #expect(optionen.mitTextfassung == true)
    }

    @Test func eineSeiteProFolie() {
        let seiten = VisuellerExport.seiten(fuer: deck, proSchritt: false)
        #expect(seiten == [.init(folie: 0, schritt: nil), .init(folie: 1, schritt: nil), .init(folie: 2, schritt: nil)])
    }

    @Test func eineSeiteProSchrittWieImVortrag() {
        let seiten = VisuellerExport.seiten(fuer: deck, proSchritt: true)
        #expect(seiten == [
            .init(folie: 0, schritt: nil),
            .init(folie: 1, schritt: nil), .init(folie: 1, schritt: 1), .init(folie: 1, schritt: 2),
            .init(folie: 2, schritt: nil),
        ])
    }

    @Test func dateinamenAusDemTitel() {
        let namen = VisuellerExport.Dateinamen(titel: "Dev Deck")
        #expect(namen.ordner == "Dev Deck – PDF")
        #expect(namen.pdf == "Dev Deck.pdf")
        #expect(namen.textfassung == "Dev Deck – Textfassung.html")
    }

    @Test func dateinamenOhneUnerlaubteZeichen() {
        let namen = VisuellerExport.Dateinamen(titel: "Swift: 1/2 ")
        #expect(namen.pdf == "Swift – 1-2.pdf")
    }

    @Test func titelDesDecks() {
        #expect(VisuellerExport.titel(von: deck) == "Start")
        #expect(VisuellerExport.titel(von: Deck(sprache: "de", slides: [])) == "Präsentation")
    }

    @Test func notizenseitenSindA4Hochkant() {
        #expect(VisuellerExport.notizenseite == CGSize(width: 595, height: 842))
    }
}
