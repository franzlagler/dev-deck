import Foundation
import Testing
@testable import DevDeckCore

/// Slides start at `<h2>`; the `<h1>` belongs to the page in the HTML export (ADR 0035).
@Suite("Überschriftenebenen: h2 für Folien")
struct UeberschriftenEbenenTests {
    // MARK: Adopting older decks

    @Test func aeltereFolieRuecktEineEbeneTiefer() {
        #expect(Ueberschriften.uebernimm("<h1>Titel</h1><h2>Teil</h2><h3 class=\"x\">Unter</h3>")
                == "<h2>Titel</h2><h3>Teil</h3><h4 class=\"x\">Unter</h4>")
        #expect(Ueberschriften.uebernimm("<h1>T</h1><h5>a</h5><h6>b</h6>") == "<h2>T</h2><h6>a</h6><h6>b</h6>")
    }

    @Test func neueFolienBleibenUnveraendert() {
        let neu = "<h2>Titel</h2><h3>Teil</h3>"
        #expect(Ueberschriften.uebernimm(neu) == neu)
        // Repeatable: after the adoption there is no <h1> any more.
        let einmal = Ueberschriften.uebernimm("<h1>Titel</h1><h2>Teil</h2>")
        #expect(Ueberschriften.uebernimm(einmal) == einmal)
    }

    @Test func codeUndTextBleibenUnberuehrt() {
        let html = "<h1>Titel</h1><pre><code>&lt;h1&gt;x&lt;/h1&gt;</code></pre><p>h1 und h2</p>"
        #expect(Ueberschriften.uebernimm(html) == "<h2>Titel</h2><pre><code>&lt;h1&gt;x&lt;/h1&gt;</code></pre><p>h1 und h2</p>")
    }

    @Test func oeffnenUebernimmtAeltereDecks() throws {
        let alt = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h1>Alt</h1><h2>Teil</h2>")])
        let geladen = try Deck(package: alt.package())
        #expect(geladen.slides[0].html == "<h2>Alt</h2><h3>Teil</h3>")
        #expect(geladen.slides[0].folientitel == "Alt")
        // Opening a second time shifts nothing any more.
        #expect(try Deck(package: geladen.package()).slides[0].html == "<h2>Alt</h2><h3>Teil</h3>")
    }

    // MARK: Regeln

    @Test func folientitelIstDieH2() {
        #expect(Slide(id: "a", html: "<h2>Titel</h2>").folientitel == "Titel")
        #expect(Slide(id: "a", html: "<h1>Titel</h1>").folientitel == nil)
        #expect(Regelwerk.standard.pruefe(Slide(id: "a", html: "<h2>Titel</h2><h3>Teil</h3>")).isEmpty)
    }

    @Test func h1InDerFolieIstEinBefund() {
        let befunde = Regelwerk.standard.pruefe(Slide(id: "a", html: "<h1>Titel</h1>"))
        #expect(befunde.contains { $0.regel == .folientitel })
        let mitH2 = Regelwerk.standard.pruefe(Slide(id: "a", html: "<h1>Seite</h1><h2>Titel</h2>")).filter { $0.regel == .ueberschriften }
        #expect(mitH2.count == 1 && mitH2[0].meldung.contains("<h1>"))
    }

    @Test func ebenenBeginnenBeiH2() {
        let sprung = Regelwerk.standard.pruefe(Slide(id: "a", html: "<h2>Titel</h2><h4>zu tief</h4>")).filter { $0.regel == .ueberschriften }
        #expect(sprung.count == 1)
        #expect(Regelwerk.standard.pruefe(Slide(id: "a", html: "<h2>Titel</h2><h3>a</h3><h4>b</h4><h3>c</h3>")).isEmpty)
    }

    // MARK: Export

    @Test func exportNutztSectionsUndEineSeitenH1() {
        let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>Erste</h2>"), Slide(id: "b", html: "<h2>Zweite</h2>")],
                        seitentitel: "Vortrag <Swift>")
        let html = HTMLExport.index(deck)
        #expect(!html.contains("<article"))
        #expect(html.contains(#"<section class="slide" id="folie-1">"#) && html.contains(#"<section class="slide" id="folie-2">"#))
        #expect(html.components(separatedBy: "<h1>").count == 2)
        #expect(html.contains("<h1>Vortrag &lt;Swift&gt;</h1>"))
        #expect(html.contains("<title>Vortrag &lt;Swift&gt;</title>"))
    }

    @Test func ohneSeitentitelNimmtDerExportDenTitelDerErstenFolie() {
        let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>Erste</h2>")])
        #expect(deck.seitenueberschrift == "Erste")
        #expect(HTMLExport.index(deck).contains("<h1>Erste</h1>"))
        #expect(Deck(sprache: "de", slides: [], seitentitel: "   ").seitenueberschrift == Decktexte(sprache: "de").praesentation)
    }

    @Test func seitentitelWirdGespeichert() throws {
        let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")], seitentitel: "Mein Vortrag")
        #expect(try Deck(package: deck.package()).seitentitel == "Mein Vortrag")
        #expect(try Deck(package: Deck(sprache: "de", slides: []).package()).seitentitel == "")
    }

    @Test func folieneinhaltEnthaeltKeineH1() {
        for vorlage in Vorlage.allCases {
            let html = vorlage.html(in: Deck(sprache: "de", slides: []))
            #expect(!html.contains("<h1"), "\(vorlage)")
        }
    }
}
