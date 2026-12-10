import Foundation
import Testing
@testable import DevDeckCore

/// Vollbild: an image across the whole slide, as content with a text alternative (ADR 0027).
@Suite("Full screen")
struct FullscreenTests {
    private func deck(language: String = "de") -> Deck {
        var d = Deck(language: language, slides: [], media: ["moodboard.png": Data([0x89, 0x50, 0x4e, 0x47])])
        d.setTextAlternative(TextAlternative(text: "Farbflächen in Blau und Koralle", decorative: false), forMedium: "moodboard.png")
        return d
    }

    @Test func layoutInTheGallery() {
        #expect(SlideLayout.allCases.suffix(2) == [.fullscreen, .empty])
        #expect(SlideLayout.fullscreen.name == "Full screen")
        #expect(SlideLayout.fullscreen.slideType == .fullscreen)
        #expect(SlideLayout.fullscreen.needsImage)
        #expect(!SlideLayout.empty.needsImage)
        Localization.$overwritten.withValue("en") { #expect(SlideLayout.fullscreen.name == "Full screen") }
    }

    @Test func htmlWithInvisibleTitleAndCaption() {
        let html = SlideLayout.fullscreen(title: "Moodboard", medium: "moodboard.png", caption: "Abb. 1 – Farben", in: deck())
        #expect(html == """
        <h2 class="visually-hidden">Moodboard</h2>
        <figure>
          <img src="media/moodboard.png" alt="Farbflächen in Blau und Koralle">
          <figcaption>Abb. 1 – Farben</figcaption>
        </figure>
        """)
        #expect(Rules.standard.check(Slide(id: "s", html: html)).isEmpty)
    }

    @Test func withoutCaptionNoFigcaption() {
        let html = SlideLayout.fullscreen(title: "", medium: "moodboard.png", caption: "  ", in: deck(language: "en"))
        #expect(!html.contains("figcaption"))
        // Without a title of its own a placeholder in the deck's language.
        #expect(html.hasPrefix(#"<h2 class="visually-hidden">Hidden title</h2>"#))
    }

    @Test func ownTextsAreMasked() {
        let html = SlideLayout.fullscreen(title: "A <b> & C", medium: "moodboard.png", caption: "x < y", in: deck())
        #expect(html.contains(">A &lt;b&gt; &amp; C</h2>"))
        #expect(html.contains("<figcaption>x &lt; y</figcaption>"))
    }

    @Test func newSlideInDeck() throws {
        var d = deck()
        let id = d.newFullscreenSlide(by: nil, title: "Moodboard", medium: "moodboard.png", caption: "")
        let slide = try #require(d.slides.first { $0.id == id })
        // The slide type Vollbild carries the layout, there is no class in the HTML (ADR 0050).
        #expect(slide.html.contains("<figure>") && !slide.html.contains("fullscreen"))
        #expect(slide.slideTitle == "Moodboard")
        #expect(slide.slideType == .fullscreen)
    }

    @Test func galleryPreviewWithoutMedium() {
        // The gallery shows the layout with a mountain landscape in the Theme's colors – without a finding (no colorful sample image).
        var theme = Theme.standard
        theme.values["color-text-muted"] = "#000000"
        theme.values["color-background"] = "#ffffff"
        let own = SlideLayout.fullscreen.html(in: Deck(language: "de", slides: [], theme: theme))
        #expect(own.contains("%23bfbfbf") && own.contains("%23808080"))
        #expect(!own.contains("f9d36b"))
        #expect(own.contains("Berglandschaft"))
        let html = SlideLayout.fullscreen.html(in: Deck(language: "de", slides: []))
        #expect(html.contains("<figure>") && !html.contains("fullscreen"))
        #expect(Rules.standard.check(Slide(id: "s", html: html, slideType: .fullscreen)).isEmpty)
    }

    @Test func stylesheetFillsTheSlide() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains("section[aria-roledescription] > figure.fullscreen { position: absolute; inset: 0; margin: 0; }"))
        #expect(style.contains("section[aria-roledescription] > figure.fullscreen > img { width: 100%; height: 100%; max-width: none; object-fit: cover; }"))
        // The caption sits in the box in checked colors, never directly on the image.
        #expect(style.contains("section[aria-roledescription] > figure.fullscreen > figcaption { position: absolute; left: var(--space-slide); bottom: var(--space-slide); max-width: 60%; background: var(--color-background); color: var(--color-text);"))
    }

    @Test func textVersionHasImageAndCaption() {
        let slide = Slide(id: "s", html: SlideLayout.fullscreen(title: "Moodboard", medium: "moodboard.png", caption: "Abb. 1", in: deck()))
        let text = TextVersion.html(for: Deck(language: "de", slides: [slide]), withNotes: false)
        #expect(text.contains("Farbflächen in Blau und Koralle"))
        #expect(text.contains("Abb. 1"))
    }

    @Test func noClassNameMoreInCatalogAndOnAgent() {
        #expect(!Classes.catalog.contains { $0.name == "fullscreen" })
        #expect(!AgentContext.systemPrompt.contains(#"class="fullscreen""#))
        #expect(AgentContext.systemPrompt.contains("fullscreen"))
    }

    @Test func theScaffoldMarksTheFigure() {
        let html = "<h2 class=\"visually-hidden\">T</h2>\n<figure>\n  <img src=\"media/moodboard.png\" alt=\"x\">\n</figure>"
        let slide = Slide(id: "s", html: html, slideType: .fullscreen)
        #expect(SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide])).contains(#"<figure class="fullscreen">"#))
        // On a free slide the same figure remains an ordinary figure.
        let free = Slide(id: "f", html: html)
        #expect(!SlidesScaffold.document(for: free, in: Deck(language: "de", slides: [free])).contains(#"<figure class="fullscreen">"#))
    }

    @Test func olderFullscreenSlidesAreForSlideType() {
        let alt = #"<h2 class="visually-hidden">T</h2><figure class="fullscreen"><img src="media/a.png" alt="x"></figure>"#
        let (html, kind) = SlideType.adopt(from: alt)
        #expect(kind == .fullscreen)
        #expect(html == #"<h2 class="visually-hidden">T</h2><figure><img src="media/a.png" alt="x"></figure>"#)
        #expect(Slide(id: "a", html: alt).effectiveSlideType == .fullscreen)
        #expect(SlideType.adopt(from: "<h2>T</h2><figure><img src=\"x\" alt=\"y\"></figure>").kind == nil)
    }

    @Test func fullscreenIsFramed() {
        #expect(SlideLayout.fullscreen.slideType == .fullscreen)
        #expect(SlideLayout.fullscreen.framed)
        #expect(SlideType.fullscreen.className == nil)
        #expect(SlideType.fullscreen.name == "Full screen")
    }
}
