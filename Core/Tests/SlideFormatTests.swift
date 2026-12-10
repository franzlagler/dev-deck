import Foundation
import Testing
@testable import DevDeckCore

/// A framed slide overrides individual design options of the Theme (ADR 0054).
@Suite("Format of the slide")
struct SlideFormatTests {
    private let title = Slide(id: "t", html: "<h2>Titel</h2>", slideType: .titleSlide)
    private func with(_ slide: Slide, _ values: [String: String]) -> Slide { var s = slide; s.design = values; return s }

    // MARK: Storage

    @Test func isInPackageStored() throws {
        let a = with(title, ["title-align": "start", "title-size": "2xl"])
        let b = Slide(id: "b", html: "<h2>B</h2>")
        let deck = Deck(language: "de", slides: [a, b])
        let loaded = try Deck(package: deck.package())
        #expect(loaded.slides[0].design == ["title-align": "start", "title-size": "2xl"])
        #expect(loaded.slides[1].design.isEmpty)
        #expect(loaded == deck)
    }

    @Test func withoutOverridesStaysThePackageLikeBefore() throws {
        let manifest = try #require(Deck(language: "de", slides: [title]).package().fileWrappers?["manifest.json"]?.regularFileContents)
        #expect(!String(decoding: manifest, as: UTF8.self).contains("design"))
    }

    // MARK: Which options

    @Test func onlyTheOptionsTheSlideTypeAreOverridable() {
        let titleSlide = DesignSchema.overridable(for: .titleSlide).map(\.name)
        #expect(titleSlide == ["title-align", "title-valign", "title-size", "title-weight", "subtitle-color", "subtitle-font"])
        let agenda = DesignSchema.overridable(for: .agenda).map(\.name)
        #expect(agenda.contains("agenda-direction") && agenda.contains("agenda-number-size") && !agenda.contains("title-align"))
        #expect(DesignSchema.overridable(for: .standard).isEmpty)
    }

    @Test func theBackgroundStaysAOwnProperty() {
        for kind in [SlideType.titleSlide, .section, .statement, .agenda] {
            let names = DesignSchema.overridable(for: kind).map(\.name)
            #expect(!names.contains { $0.hasSuffix("-background") || $0.contains("-image-") || $0.hasSuffix("-background-image") }, "\(kind)")
        }
    }

    // MARK: Theme of the slide

    @Test func theThemeTheSlideHasTheOverrides() {
        let slide = with(title, ["title-align": "start"])
        #expect(Theme.standard.design("title-align") == "center")
        #expect(Theme.standard.`for`(slide).design("title-align") == "start")
        // The deck's Theme stays unchanged; other options too.
        #expect(Theme.standard.`for`(slide).design("title-size") == Theme.standard.design("title-size"))
    }

    @Test func invalidIsIgnored() {
        let slide = with(title, ["title-align": "diagonal",            // value not in the selection
                                "agenda-direction": "horizontal",     // other Folienart
                                "title-background": "image",          // background is a property of its own
                                "exists-es-not": "x"])
        #expect(Theme.standard.`for`(slide) == Theme.standard)
    }

    @Test func freeSlideHasNoOverrides() {
        let free = with(Slide(id: "f", html: "<h2>F</h2>"), ["title-align": "start"])
        #expect(Theme.standard.`for`(free) == Theme.standard)
    }

    @Test func setValuesListsTheEffective() {
        let slide = with(title, ["title-align": "start", "agenda-direction": "horizontal", "title-size": "9xl"])
        #expect(slide.effectiveFormat == ["title-align": "start"])
    }

    // MARK: Appearance

    @Test func thePreviewTakesTheThemeTheSlide() {
        let slide = with(title, ["title-align": "start"])
        let deck = Deck(language: "de", slides: [slide])
        let html = SlidesScaffold.document(for: slide, in: deck)
        #expect(html.contains(Design.css(for: Theme.standard.`for`(slide))))
        #expect(!html.contains(Design.css(for: Theme.standard)))
    }

    @Test func theExportClampedItsRulesOnTheSlide() {
        let a = with(title, ["title-align": "start"])
        let b = Slide(id: "b", html: "<h2>Titel</h2>", slideType: .titleSlide)
        let deck = Deck(language: "de", slides: [a, b])
        let css = Design.slidesCss(for: deck)
        #expect(css.contains(#"section[aria-roledescription][data-format="1"] .title-slide {"#))
        #expect(!css.contains(#"data-format="2""#))
        #expect(Design.slidesCss(for: Deck(language: "de", slides: [b])).isEmpty)
        #expect(Background.formatAttribute(for: a, number: 1) == #" data-format="1""#)
        #expect(Background.formatAttribute(for: b, number: 2) == "")
    }

    @Test func theExportCarriesAttributeAndRule() throws {
        let a = with(title, ["title-align": "start"])
        let deck = Deck(language: "de", slides: [a, Slide(id: "b", html: "<h2>Titel</h2>", slideType: .titleSlide)])
        let files = HTMLExport.files(for: deck)
        let index = String(decoding: try #require(files["index.html"]), as: UTF8.self)
        let style = String(decoding: try #require(files["style.css"]), as: UTF8.self)
        #expect(index.contains(#"data-format="1""#) && !index.contains(#"data-format="2""#))
        #expect(style.contains(#"section[aria-roledescription][data-format="1"] .title-slide {"#))
    }
}

@Suite("Preview while zooming")
struct PreviewZoomTests {
    @Test func fontStaysOnZoomingInForm() {
        let slide = Slide(id: "a", html: "<h2>A</h2>")
        let html = SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide]))
        #expect(html.contains("html { text-rendering: geometricPrecision; }"))
    }
}
