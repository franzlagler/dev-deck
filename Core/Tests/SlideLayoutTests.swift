import Foundation
import Testing
@testable import DevDeckCore

@Suite("Vorlagen")
struct LayoutsTests {
    private let emptyDeck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>Start</h2>")])

    @Test func orderAndNames() {
        #expect(SlideLayout.allCases.map(\.name) == [
            "Title slide", "Agenda", "Section", "Statement", "Full screen", "Blank",
        ])
    }

    @Test(arguments: SlideLayout.allCases)
    func eachLayoutGeneratesASlideWithoutFindings(_ layout: SlideLayout) {
        let slide = Slide(id: "v", html: layout.html(in: emptyDeck))
        #expect(Rules.standard.check(slide).isEmpty, "\(layout.name)")
        #expect(slide.slideTitle != nil, "\(layout.name)")
        #expect(CodeSteps.error(in: slide).isEmpty)
    }

    @Test func framedAndFree() {
        // The gallery shows the Vorlagen in two groups like the Folienarten (ADR 0047).
        #expect(SlideLayout.allCases.filter(\.framed) == [.titleSlide, .agenda, .section, .statement, .fullscreen])
        #expect(SlideLayout.allCases.filter { !$0.framed } == [.empty])
        // Framed Vorlagen come before the free ones.
        #expect(SlideLayout.allCases.prefix(5).allSatisfy { $0.framed })
        for layout in SlideLayout.allCases { #expect(layout.framed == (layout.slideType != .standard), "\(layout.name)") }
    }

    @Test func titleAndSubtitleAreAlwaysPresent() {
        // No more switches: title visible, subtitle in Leer and Agenda; the Titelfolie has always had it.
        for layout in [SlideLayout.empty, .agenda] {
            let html = layout.html(in: emptyDeck)
            #expect(html.contains("<hgroup>") && html.contains("<p>Untertitel</p>"), "\(layout.name)")
            #expect(!html.contains("visually-hidden"), "\(layout.name)")
        }
        for layout in [SlideLayout.statement, .section] { #expect(!layout.html(in: emptyDeck).contains("<hgroup>"), "\(layout.name)") }
        #expect(SlideLayout.titleSlide.html(in: emptyDeck).contains("<p>Untertitel</p>"))
    }

    @Test func titlePlusContentExistsEsNotMore() {
        #expect(SlideLayout(rawValue: "titleContent") == nil)
        #expect(!SlideLayout.allCases.map(\.name).contains("Title + Content"))
    }

    @Test func newDeckStartsWithATitleSlide() {
        let deck = Deck.new(language: "en")
        #expect(deck.slides.count == 1)
        #expect(deck.slides[0].slideType == .titleSlide)
        #expect(deck.slides[0].html == SlideLayout.titleSlide.html(in: deck))
        #expect(deck.slides[0].slideTitle == "Presentation title")
        #expect(Deck.new(language: "de").slides[0].slideTitle == "Titel der Präsentation")
        #expect(Rules.standard.check(deck.slides[0]).isEmpty)
    }

    @Test func emptyContainsOnlyTitleAndSubtitle() {
        #expect(SlideLayout.empty.html(in: emptyDeck) == "<hgroup>\n  <h2>Titel</h2>\n  <p>Untertitel</p>\n</hgroup>")
        #expect(!SlideLayout.empty.html(in: emptyDeck).contains("<ul>"))
    }

    @Test func columnsExistsEsAsBuildingBlockNotAsLayout() {
        // Two columns is no longer a Vorlage (ADR 0049): Leer and the Baustein „Spalten“ from „Einfügen“ replace it.
        #expect(SlideLayout(rawValue: "columns") == nil)
        #expect(!SlideLayout.allCases.map(\.name).contains("Two Columns"))
        #expect(SlidesElement.columns.html(in: emptyDeck)?.hasPrefix(#"<div class="columns">"#) == true)
    }

    @Test func noLayoutsForUnequalColumns() {
        #expect(SlideLayout(rawValue: "spalten3366") == nil)
        #expect(SlideLayout(rawValue: "spalten6633") == nil)
    }

    @Test func statementIsTheSlideTitle() {
        let slide = Slide(id: "s", html: SlideLayout.statement.html(in: emptyDeck))
        // The wrapper puts the scaffold around the content (ADR 0016).
        #expect(slide.html.hasPrefix("<h2>"))
        #expect(SlideLayout.statement.slideType == .statement)
        #expect(slide.slideTitle == "Eine Aussage oder Frage")
    }

    @Test func sectionCountsTheParts() {
        var deck = emptyDeck
        #expect(SlideLayout.section.html(in: deck).contains("<p>Teil 1</p>"))
        deck.slides.append(Slide(id: "s", html: SlideLayout.section.html(in: deck), slideType: .section))
        #expect(SlideLayout.section.html(in: deck).contains("<p>Teil 2</p>"))
    }

    @Test func agendaTakesOverTheSections() {
        var deck = emptyDeck
        deck.slides.append(Slide(id: "s1", html: #"<div class="section"><p>Teil 1</p><h2>Grundlagen</h2></div>"#))
        deck.slides.append(Slide(id: "x", html: "<h2>Zwischendurch</h2>"))
        deck.slides.append(Slide(id: "s2", html: #"<div class="section"><h2>Praxis &amp; Alltag</h2></div>"#))
        let html = SlideLayout.agenda.html(in: deck)
        #expect(html.contains("<ol>") && !html.contains(#"class="agenda""#))
        #expect(html.contains("<li>Grundlagen<p>Unterzeile</p></li>\n  <li>Praxis &amp; Alltag<p>Unterzeile</p></li>"))
        #expect(!html.contains("Zwischendurch"))
    }

    @Test func agendaWithoutSectionsWithPlaceholders() {
        let html = SlideLayout.agenda.html(in: emptyDeck)
        #expect(html.contains("<li>Erster Abschnitt<p>Unterzeile</p></li>"))
        // Every point has a sub-line from the start; without it nobody would ever discover it.
        #expect(HTMLFragment(html).elements("li").allSatisfy { !$0.descendants("p").isEmpty })
    }

    @Test func englishSubtitle() {
        #expect(SlideLayout.agenda.html(in: Deck(language: "en", slides: [])).contains("<li>First section<p>Subline</p></li>"))
    }

    @Test func englishPlaceholder() {
        let deck = Deck(language: "en", slides: [])
        #expect(SlideLayout.empty.html(in: deck) == "<hgroup>\n  <h2>Title</h2>\n  <p>Subtitle</p>\n</hgroup>")
        #expect(SlideLayout.section.html(in: deck).contains("<p>Part 1</p>"))
    }

    @Test func newSlideFromLayoutByTheSelection() {
        var deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>"), Slide(id: "b", html: "<h2>B</h2>")])
        let id = deck.newSlide(by: "a", layout: .empty)
        #expect(deck.slides.map(\.id) == ["a", id, "b"])
        #expect(deck.slides[1].html.contains("<hgroup>"))
    }

    // MARK: Gestaltung

    @Test func layoutsFillTheHeightBelowTheTitle() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains(":has(> .columns"))
        #expect(style.contains("grid-template-columns: 1fr 2fr"))
        #expect(style.contains("grid-template-columns: 2fr 1fr"))
        #expect(style.contains("flex: 1"))
    }

    @Test func sectionStandsOnTheAccentColor() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains(".section {"))
        #expect(style.contains("background: var(--color-accent); color: var(--color-on-accent)"))
    }

    @Test func layoutsClassesAreTheAgentKnown() {
        // Folienarten are no longer classes but a property (ADR 0016).
        for className in ["slide_type_set", "titleSlide", "statement", "section", "columns", "columns-2-1", "columns-1-2", "agenda"] {
            #expect(AgentContext.systemPrompt.contains(className), "\(className)")
        }
    }
}
