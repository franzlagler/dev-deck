import Foundation
import Testing
@testable import DevDeckCore

@Suite("Background of a slide")
struct BackgroundTests {
    private let title = "<h2>Start</h2>"

    private func deck(_ background: Background?, html: String = "<h2>Folie</h2><p>Text</p>", theme: Theme = .standard) -> Deck {
        let kind: SlideType = html == title ? .titleSlide : .standard
        return Deck(language: "de", slides: [Slide(id: "s", html: html, background: background, slideType: kind)], theme: theme)
    }

    private func findings(_ deck: Deck) -> [Finding] {
        Rules.standard.check(deck).filter { $0.rule == .background }
    }

    // MARK: Saving

    @Test func isInPackageStored() throws {
        var d = deck(.gradient("#0b2e59", "#0b5cad", direction: .diagonal))
        d.slides.append(Slide(id: "t", html: title, background: .image("welle.png", display: .fit), slideType: .titleSlide))
        let package = try d.package()
        #expect(package.fileWrappers?["slides"]?.fileWrappers?["s.hintergrund.json"] != nil)
        #expect(try Deck(package: package) == d)
    }

    @Test func withoutBackgroundNoFile() throws {
        let package = try deck(nil).package()
        #expect(package.fileWrappers?["slides"]?.fileWrappers?.keys.contains("s.hintergrund.json") == false)
    }

    @Test func oldBackgroundImageInHTMLIsAdopted() throws {
        let alt = "<img class=\"background\" src=\"medien/welle.png\" alt=\"\" role=\"presentation\">\n" + title
        let package = try Deck(language: "de", slides: [Slide(id: "s", html: alt)]).package()
        let loaded = try Deck(package: package)
        #expect(loaded.slides[0].html == title)
        #expect(loaded.slides[0].background == .image("welle.png"))
    }

    // MARK: Color and gradient

    @Test func colorsAreUnified() {
        #expect(Background.color("#ABC").colors == ["#aabbcc"])
        #expect(Background.color("rgb(255, 0, 0)").colors == ["#ff0000"])
    }

    @Test func cssTheKinds() {
        #expect(Background.color("#112233").cssValue == "#112233")
        #expect(Background.gradient("#000000", "#ffffff").cssValue == "linear-gradient(to bottom, #000000, #ffffff)")
        #expect(Background.gradient("#000000", "#ffffff", direction: .byRight).cssValue == "linear-gradient(to right, #000000, #ffffff)")
        #expect(Background.gradient("#000000", "#ffffff", direction: .diagonal).cssValue == "linear-gradient(to bottom right, #000000, #ffffff)")
        #expect(Background.gradient("#000000", "#ffffff", direction: .circle).cssValue == "radial-gradient(circle, #000000, #ffffff)")
        #expect(Background.image("welle.png").cssValue == nil)
    }

    @Test func lightColorKeepsTheThemeFont() {
        let h = Background.color("#fff8e1")
        #expect(h.fontColors(for: .standard) == .theme)
        #expect(h.contrast(for: .standard)! >= 4.5)
        #expect(findings(deck(h)).isEmpty)
    }

    @Test func darkColorTakesTheFontOnAccent() {
        let h = Background.color("#101820")
        #expect(h.fontColors(for: .standard) == .onAccent)
        #expect(findings(deck(h)).isEmpty)
    }

    @Test func mediumGraySufficesForNo() {
        let h = Background.color("#777777")
        #expect(h.fontColors(for: .standard) == nil)
        let found = findings(deck(h))
        #expect(found.count == 1)
        #expect(found.first?.slideID == "s")
        #expect(found.first?.message.contains("Kontrast") == true)
    }

    @Test func gradientIsAnEveryPlaceChecked() {
        // Both ends on their own would have enough contrast, just not with the same text.
        let h = Background.gradient("#ffffff", "#000000")
        let samples = h.samples(for: .standard)
        #expect(samples.count > 20)
        #expect(samples.first == Color(red: 255, green: 255, blue: 255))
        #expect(samples.last == Color(red: 0, green: 0, blue: 0))
        #expect(h.fontColors(for: .standard) == nil)
        #expect(findings(deck(h)).count == 1)
    }

    @Test func softGradientIsInOrder() {
        #expect(Background.gradient("#ffffff", "#e8eef7").fontColors(for: .standard) == .theme)
        #expect(Background.gradient("#0b2e59", "#0b5cad").fontColors(for: .standard) == .onAccent)
    }

    @Test func invalidColorIsAFinding() {
        var h = Background.color("#ffffff")
        h.colors = ["blue"]
        #expect(findings(deck(h)).count == 1)
    }

    @Test func themeSwitchCanAFindingProduce() {
        var dark = Theme.standard
        dark.values["color-text"] = "#ffffff"
        dark.values["color-text-muted"] = "#dddddd"
        dark.values["color-heading"] = "#ffffff"
        dark.values["color-link"] = "#ffffff"
        dark.values["color-on-accent"] = "#ffffff"
        let h = Background.color("#fff8e1")
        #expect(findings(deck(h, theme: dark)).count == 1)
    }

    // MARK: Theme colors as a reference

    @Test func themeColorStaysAReference() {
        let h = Background.color("var(--color-accent)")
        #expect(h.colors == ["var(--color-accent)"])
        #expect(h.hasValidColors)
        #expect(h.fontColors(for: .standard) == .onAccent)
    }

    @Test func referenceFollowsWithTheThemeWith() {
        var light = Theme.standard
        light.values["color-accent"] = "#fff8e1"
        let h = Background.color("var(--color-accent)")
        #expect(h.samples(for: light) == [Color(red: 0xff, green: 0xf8, blue: 0xe1)])
        #expect(h.fontColors(for: light) == .theme)
    }

    @Test func slidesCSSResolvesReferencesOn() {
        // The slide redefines text Tokens; the background must therefore be a fixed value.
        let d = deck(.gradient("var(--color-heading)", "var(--color-accent)"))
        #expect(Background.css(for: d).contains("background: linear-gradient(to bottom, \(Theme.standard.value("color-heading")), \(Theme.standard.value("color-accent")));"))
    }

    @Test func unknownTokenIsInvalid() {
        #expect(!Background.color("var(--space-gap)").hasValidColors)
        #expect(!Background.color("var(--gibt-es-nicht)").hasValidColors)
        #expect(findings(deck(.color("var(--space-gap)"))).count == 1)
    }

    // MARK: Scaffold

    @Test func scaffoldSetsTheBackgroundTheSlide() {
        let d = deck(.color("#fff8e1"))
        let html = SlidesScaffold.document(for: d.slides[0], in: d)
        #expect(html.contains(#"<section aria-roledescription="Folie" aria-label="Folie 1 von 1: Folie" data-background="1">"#))
        #expect(html.contains(#"section[data-background="1"] { background: #fff8e1; }"#))
        #expect(!html.contains("<img class=\"background\""))
    }

    @Test func withoutBackgroundNoAttribute() {
        let d = deck(nil)
        #expect(!SlidesScaffold.document(for: d.slides[0], in: d).contains("data-background"))
    }

    @Test func fontOnAccentDefinedTheTextColorsFor() {
        let css = Background.css(for: deck(.color("#101820")))
        let on = Theme.standard.value("color-on-accent")
        #expect(css.contains(#"section[data-background="1"] { background: #101820; --color-text: \#(on); --color-text-muted: \#(on); --color-heading: \#(on); --color-link: \#(on); --color-border: \#(on); }"#))
        // Areas on the slide keep their checked Theme colors.
        #expect(css.contains(#"section[data-background="1"] :is(.box, :is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid) > li, .hierarchy .node, .matrix td, pre, th, :not(pre) > code, :is(.callout-info, .callout-success, .callout-warning, .callout-error)) { --color-text: \#(Theme.standard.value("color-text"));"#))
    }

    @Test func layoutsAreTransparent() {
        let css = Background.css(for: deck(.color("#fff8e1"), html: title))
        #expect(css.contains(#"section[data-background="1"] > :is(.title-slide, .section, .statement) { background: transparent; color: var(--color-text); }"#))
        #expect(css.contains(#"section[data-background="1"] > :is(.title-slide, .section, .statement) h2 { color: var(--color-heading); }"#))
    }

    @Test func accentTextStaysOnlyWhenErSuffices() {
        var theme = Theme.standard
        theme.designValues["subtitle-color"] = "accent"
        let light = Background.css(for: deck(.color("#ffffff"), theme: theme))
        #expect(light.contains("section[data-background=\"1\"] > :is(.title-slide, .section, .statement) hgroup > p { color: var(--color-accent); }"))
        let dark = Background.css(for: deck(.color("#101820"), theme: theme))
        #expect(dark.contains("section[data-background=\"1\"] > :is(.title-slide, .section, .statement) hgroup > p { color: var(--color-text-muted); }"))
    }

    @Test func imageNeedsNoOwnCSS() {
        #expect(Background.css(for: deck(.image("welle.png"), html: title)).isEmpty)
    }

    @Test func htmlExportSetsTheBackgrounds() throws {
        var d = deck(.color("#fff8e1"))
        d.slides.append(Slide(id: "t", html: title, background: .image("welle.png"), slideType: .titleSlide))
        let files = HTMLExport.files(for: d)
        let index = String(decoding: try #require(files["index.html"]), as: UTF8.self)
        let style = String(decoding: try #require(files["style.css"]), as: UTF8.self)
        #expect(index.contains(#"data-background="1""#))
        #expect(index.contains(#"<img class="background" src="medien/welle.png" alt="">"#))
        #expect(style.contains(#"section[data-background="1"] { background: #fff8e1; }"#))
    }

    @Test func rule10StaysForTheHTML() {
        let slide = Slide(id: "s", html: #"<h2 style="color: #ff0000">T</h2>"#, background: .color("#ffffff"))
        #expect(Rules.standard.check(slide).map(\.rule) == [.tokenColors])
    }
}

@Suite("Agent sets the background")
struct AgentBackgroundTests {
    private func deck() -> Deck {
        var d = Deck(language: "de", slides: [
            Slide(id: "t", html: #"<div class="title-slide"><h2>Start</h2></div>"#),
            Slide(id: "s", html: "<h2>Folie</h2>"),
        ])
        d.addMediumAdd(fileName: "welle.png", data: Data([1]))
        return d
    }

    private func set(_ input: JSONValue, _ d: inout Deck) -> ToolResult {
        var w = AgentTools()
        return w.runFrom(name: "background_set", input: input, deck: &d)
    }

    @Test func toolIsDescribed() {
        #expect(AgentTools.definitions.contains { $0["name"]?.text == "background_set" })
    }

    @Test func color() {
        var d = deck()
        let e = set(["slide_id": "s", "kind": "color", "colors": ["#101820"]], &d)
        #expect(!e.isError)
        #expect(d.slides[1].background == .color("#101820"))
        #expect(e.content["fontColors"]?.text == "onAccent")
        #expect(e.logger == "Hintergrund von Folie 2 geändert")
    }

    @Test func gradient() {
        var d = deck()
        let e = set(["slide_id": "s", "kind": "gradient", "colors": ["#ffffff", "#e8eef7"], "direction": "to-right"], &d)
        #expect(!e.isError)
        #expect(d.slides[1].background == .gradient("#ffffff", "#e8eef7", direction: .byRight))
    }

    @Test func toLittleContrastIsRejected() {
        var d = deck()
        let e = set(["slide_id": "s", "kind": "color", "colors": ["#777777"]], &d)
        #expect(e.isError)
        #expect(e.content["error"]?.text == "finding")
        #expect(d.slides[1].background == nil)
    }

    @Test func imageOnEverySlide() {
        var d = deck()
        #expect(!set(["slide_id": "t", "kind": "image", "medium": "welle.png", "display": "contain"], &d).isError)
        #expect(d.slides[0].background == .image("welle.png", display: .fit))
        #expect(!set(["slide_id": "s", "kind": "image", "medium": "welle.png"], &d).isError)
        #expect(set(["slide_id": "t", "kind": "image", "medium": "fehlt.png"], &d).isError)
    }

    @Test func remove() {
        var d = deck()
        _ = set(["slide_id": "s", "kind": "color", "colors": ["#101820"]], &d)
        #expect(!set(["slide_id": "s", "kind": "keiner"], &d).isError)
        #expect(d.slides[1].background == nil)
    }

    @Test func slideReadNamesTheBackground() {
        var d = deck()
        d.setBackground(.color("#101820"), for: "s")
        var w = AgentTools()
        let e = w.runFrom(name: "slide_read", input: ["slide_id": "s"], deck: &d)
        #expect(e.content["background"]?["kind"]?.text == "color")
        #expect(e.content["background"]?["colors"]?.list == ["#101820"])
        let without = w.runFrom(name: "slide_read", input: ["slide_id": "t"], deck: &d)
        #expect(without.content["background"] == .null)
    }
}
