import CoreGraphics
import Testing
@testable import DevDeckCore

@Suite("Slide scaffold")
struct SlidesScaffoldTests {
    let deck = Deck(language: "de", slides: [
        Slide(id: "a", html: "<h2>Erste</h2>"),
        Slide(id: "b", html: "<h2>Zweite</h2>"),
    ])

    @Test func setsTheLanguageOfTheDecks() {
        let html = SlidesScaffold.document(for: deck.slides[1], in: deck)
        #expect(html.contains(#"<html lang="de">"#))
    }

    @Test func marksSlideForScreenReader() {
        let html = SlidesScaffold.document(for: deck.slides[1], in: deck)
        #expect(html.contains(#"aria-roledescription="Folie""#))
        #expect(html.contains(#"aria-label="Folie 2 von 2: Zweite""#))
    }

    @Test func containsTheFragment() {
        let html = SlidesScaffold.document(for: deck.slides[0], in: deck)
        #expect(html.contains("<h2>Erste</h2>"))
    }

    /// Regression: scaling via CSS `transform` shifted the slide out of the visible area
    /// (black preview). Scaling happens exclusively via the zoom of the view.
    @Test func scaffoldScalesNotThemselves() {
        let html = SlidesScaffold.document(for: deck.slides[0], in: deck)
        #expect(!html.contains("transform"))
        #expect(html.contains("width: 1920px; height: 1080px"))
    }

    @Test func zoomFitsSlideInTheAvailableArea() {
        #expect(SlidesScaffold.zoom(for: CGSize(width: 960, height: 540)) == 0.5)
        // Area too wide: height limits.
        #expect(SlidesScaffold.zoom(for: CGSize(width: 3000, height: 540)) == 0.5)
        // Area too tall: width limits.
        #expect(SlidesScaffold.zoom(for: CGSize(width: 480, height: 2000)) == 0.25)
    }

    @Test func zoomAtEmptyAreaIsPositive() {
        #expect(SlidesScaffold.zoom(for: .zero) > 0)
    }

    @Test func maskedSlideTitleInAttribute() {
        let deck = Deck(language: "de", slides: [Slide(id: "a", html: #"<h2>"A" &amp; B</h2>"#)])
        let html = SlidesScaffold.document(for: deck.slides[0], in: deck)
        #expect(html.contains(#"aria-label="Folie 1 von 1: &quot;A&quot; &amp; B""#))
    }
}

@Suite("Slide scaffold with Theme")
struct SlidesScaffoldThemeTests {
    @Test func containsThemeVariablesAndUsesIt() {
        let deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")],
                        theme: Theme(name: "T", values: ["color-background": "#101820"]))
        let html = SlidesScaffold.document(for: deck.slides[0], in: deck)
        #expect(html.contains("--color-background: #101820;"))
        #expect(html.contains("background: var(--color-background)"))
        #expect(html.contains("color: var(--color-heading)"))
        #expect(html.contains("font-size: var(--size-md)"))
        #expect(html.contains("padding: var(--space-slide)"))
        #expect(html.contains("var(--space-block)"))
        #expect(html.contains("var(--space-gap)"))
        #expect(html.contains("border-radius: var(--radius)"))
        #expect(html.contains("border-radius: var(--radius-small)"))
        #expect(!html.contains("#fff;"))   // no fixed colors in the scaffold anymore
    }
}

@Suite("Agent tool theme_read")
struct ThemeReadTests {
    @Test func returnsTokensAndContrasts() {
        var deck = Deck(language: "de", slides: [], theme: Theme(name: "Firma", values: ["color-text": "#999999"]))
        var w = AgentTools()
        let e = w.runFrom(name: "theme_read", input: [:], deck: &deck)
        #expect(!e.isError)
        #expect(e.content["name"]?.text == "Firma")
        let text = e.content["tokens"]?.list?.first { $0["name"]?.text == "--color-text" }
        #expect(text?["value"]?.text == "#999999")
        // Tokens are internal (ADR 0019): no longer used as var(--…).
        #expect(text?["usage"] == nil)
        let pair = e.content["contrast_pairs"]?.list?.first { $0["foreground"]?.text == "--color-text" }
        #expect(pair?["satisfies"]?.bool == false)
    }

    @Test func isDefinedAndInPromptMentioned() {
        #expect(AgentTools.definitions.contains { $0["name"]?.text == "theme_read" })
        #expect(AgentContext.systemPrompt.contains("theme_read"))
        #expect(!AgentContext.systemPrompt.contains("var(--color-"))
    }
}
