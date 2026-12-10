import Foundation
import Testing
@testable import DevDeckCore

/// Slides start at `<h2>`; the `<h1>` belongs to the page in the HTML export (ADR 0035).
@Suite("Überschriftenebenen: h2 für Folien")
struct HeadingsLevelsTests {
    // MARK: Adopting older decks

    @Test func olderSlideMovesALayerDeeper() {
        #expect(Headings.adopt("<h1>Titel</h1><h2>Teil</h2><h3 class=\"x\">Unter</h3>")
                == "<h2>Titel</h2><h3>Teil</h3><h4 class=\"x\">Unter</h4>")
        #expect(Headings.adopt("<h1>T</h1><h5>a</h5><h6>b</h6>") == "<h2>T</h2><h6>a</h6><h6>b</h6>")
    }

    @Test func newSlidesRemainUnchanged() {
        let new = "<h2>Titel</h2><h3>Teil</h3>"
        #expect(Headings.adopt(new) == new)
        // Repeatable: after the adoption there is no <h1> any more.
        let once = Headings.adopt("<h1>Titel</h1><h2>Teil</h2>")
        #expect(Headings.adopt(once) == once)
    }

    @Test func codeAndTextRemainUntouched() {
        let html = "<h1>Titel</h1><pre><code>&lt;h1&gt;x&lt;/h1&gt;</code></pre><p>h1 und h2</p>"
        #expect(Headings.adopt(html) == "<h2>Titel</h2><pre><code>&lt;h1&gt;x&lt;/h1&gt;</code></pre><p>h1 und h2</p>")
    }

    @Test func openTakesOverOlderDecks() throws {
        let alt = Deck(language: "de", slides: [Slide(id: "a", html: "<h1>Alt</h1><h2>Teil</h2>")])
        let loaded = try Deck(package: alt.package())
        #expect(loaded.slides[0].html == "<h2>Alt</h2><h3>Teil</h3>")
        #expect(loaded.slides[0].slideTitle == "Alt")
        // Opening a second time shifts nothing any more.
        #expect(try Deck(package: loaded.package()).slides[0].html == "<h2>Alt</h2><h3>Teil</h3>")
    }

    // MARK: Regeln

    @Test func slideTitleIsTheH2() {
        #expect(Slide(id: "a", html: "<h2>Titel</h2>").slideTitle == "Titel")
        #expect(Slide(id: "a", html: "<h1>Titel</h1>").slideTitle == nil)
        #expect(Rules.standard.check(Slide(id: "a", html: "<h2>Titel</h2><h3>Teil</h3>")).isEmpty)
    }

    @Test func h1InTheSlideIsAFinding() {
        let findings = Rules.standard.check(Slide(id: "a", html: "<h1>Titel</h1>"))
        #expect(findings.contains { $0.rule == .slideTitle })
        let withH2 = Rules.standard.check(Slide(id: "a", html: "<h1>Seite</h1><h2>Titel</h2>")).filter { $0.rule == .headings }
        #expect(withH2.count == 1 && withH2[0].message.contains("<h1>"))
    }

    @Test func levelsStartAtH2() {
        let jump = Rules.standard.check(Slide(id: "a", html: "<h2>Titel</h2><h4>zu tief</h4>")).filter { $0.rule == .headings }
        #expect(jump.count == 1)
        #expect(Rules.standard.check(Slide(id: "a", html: "<h2>Titel</h2><h3>a</h3><h4>b</h4><h3>c</h3>")).isEmpty)
    }

    // MARK: Export

    @Test func exportUsesSectionsAndAPagesH1() {
        let deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>First</h2>"), Slide(id: "b", html: "<h2>Zweite</h2>")],
                        pageTitle: "Vortrag <Swift>")
        let html = HTMLExport.index(deck)
        #expect(!html.contains("<article"))
        #expect(html.contains(#"<section class="slide" id="slide-1">"#) && html.contains(#"<section class="slide" id="slide-2">"#))
        #expect(html.components(separatedBy: "<h1>").count == 2)
        #expect(html.contains("<h1>Vortrag &lt;Swift&gt;</h1>"))
        #expect(html.contains("<title>Vortrag &lt;Swift&gt;</title>"))
    }

    @Test func withoutPageTitleTakesTheExportTheTitleTheFirstSlide() {
        let deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>First</h2>")])
        #expect(deck.pageHeading == "First")
        #expect(HTMLExport.index(deck).contains("<h1>First</h1>"))
        #expect(Deck(language: "de", slides: [], pageTitle: "   ").pageHeading == DeckTexts(language: "de").presentation)
    }

    @Test func pageTitleIsStored() throws {
        let deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")], pageTitle: "Mein Vortrag")
        #expect(try Deck(package: deck.package()).pageTitle == "Mein Vortrag")
        #expect(try Deck(package: Deck(language: "de", slides: []).package()).pageTitle == "")
    }

    @Test func slideContentContainsNoH1() {
        for layout in SlideLayout.allCases {
            let html = layout.html(in: Deck(language: "de", slides: []))
            #expect(!html.contains("<h1"), "\(layout)")
        }
    }
}
