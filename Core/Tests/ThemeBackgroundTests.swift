import Foundation
import Testing
@testable import DevDeckCore

@Suite("Background in the theme")
struct ThemeBackgroundTests {
    private func theme(_ choice: String, _ background: Background? = nil, range: String = "title") -> Theme {
        var t = Theme(name: "T", design: ["\(range)-background": choice])
        if let background { t.backgrounds["\(range)-background"] = background }
        return t
    }

    private func problems(_ t: Theme) -> [Finding] {
        Rules.standard.check(Deck(language: "de", slides: [], theme: t)).filter { $0.rule == .contrast }
    }

    private let title = Slide(id: "t", html: "<h2>T</h2>", slideType: .titleSlide)

    @Test func colorGradientAndImage() {
        #expect(DesignSchema.option("title-background")?.selection.map(\.value) == ["color", "gradient", "image"])
        #expect(DesignSchema.option("section-background")?.selection.map(\.value) == ["color", "gradient", "image"])
        // Statement and Agenda only have color and gradient.
        #expect(DesignSchema.option("statement-background")?.selection.map(\.value) == ["color", "gradient"])
        #expect(DesignSchema.option("agenda-background")?.selection.map(\.value) == ["color", "gradient"])
    }

    @Test func defaultsAreThemeColors() {
        #expect(Theme.standard.ownBackground("title-background") == .color("var(--color-background)"))
        #expect(Theme.standard.ownBackground("section-background") == .color("var(--color-accent)"))
        #expect(Theme.standard.ownBackground("statement-background") == .color("var(--color-background)"))
    }

    @Test func earlierSelectionAppliesAsThemeColor() {
        #expect(theme("accent").backgroundChoice("title-background") == "color")
        #expect(theme("accent").ownBackground("title-background") == .color("var(--color-accent)"))
        #expect(theme("surface", range: "section").ownBackground("section-background") == .color("var(--color-surface)"))
        #expect(Design.css(for: theme("accent")).contains(".title-slide { background: var(--color-accent); color: var(--color-on-accent);"))
    }

    @Test func presetForGradientFromThemeColors() {
        #expect(theme("gradient").ownBackground("title-background") == .gradient("var(--color-heading)", "var(--color-accent)"))
    }

    @Test func isStoredAndRead() throws {
        let t = theme("gradient", .gradient("#0b2e59", "var(--color-accent)", direction: .diagonal))
        let read = try JSONDecoder().decode(Theme.self, from: JSONEncoder().encode(t))
        #expect(read == t)
        #expect(read.ownBackground("title-background") == .gradient("#0b2e59", "var(--color-accent)", direction: .diagonal))
    }

    @Test func gradientWithFontOnAccent() {
        let css = Design.css(for: theme("gradient", .gradient("#0b2e59", "var(--color-accent)")))
        #expect(css.contains(".title-slide { background: linear-gradient(to bottom, #0b2e59, var(--color-accent)); color: var(--color-on-accent);"))
        #expect(css.contains(".title-slide h2 { color: var(--color-on-accent);"))
    }

    @Test func lightOwnColorWithThemeFont() {
        let t = theme("color", .color("#fff8e1"), range: "section")
        #expect(Design.css(for: t).contains(".section { background: #fff8e1; color: var(--color-text);"))
        #expect(problems(t).isEmpty)
    }

    @Test func toLittleContrastIsAFindingOfTheThemes() {
        let t = theme("color", .color("#777777"), range: "statement")
        let found = problems(t)
        #expect(found.count == 1)
        #expect(found.first?.concernsDeck == true)
        #expect(found.first?.message.contains("Statement") == true)
        #expect(t.backgroundProblems.map(\.range) == ["Statement"])
    }

    @Test func accentEyebrowMustSuffice() {
        var t = theme("color", .color("#0b5cad"), range: "section")
        t.designValues["section-kicker-color"] = "accent"
        #expect(problems(t).contains { $0.message.contains("kicker") })
    }

    @Test func veilOnOwnGradient() {
        var t = theme("gradient", .gradient("#0b2e59", "#0b5cad"), range: "section")
        #expect(Design.css(for: t).contains("> .section::before { content: \"\"; position: absolute; inset: 0; background: linear-gradient(to bottom, #0b2e59, #0b5cad); opacity: "))
    }

    @Test func noTokenPairsForOwnBackgrounds() {
        #expect(!theme("color", .color("#fff8e1")).contrastPairs.contains { $0.reason == "Title slide: Background" })
        // Theme colors like the surface keep their fixed pairs.
        #expect(theme("color", .color("var(--color-surface)")).contrastPairs.contains { $0.reason == "Title slide: Background" })
    }

    // MARK: Image

    @Test func imageInThemeWithoutImageTheSlide() {
        let t = theme("image")
        let deck = Deck(language: "de", slides: [title], theme: t)
        let edit = SlidesScaffold.document(for: title, in: deck, placeholder: true)
        #expect(edit.contains(#"<img class="background placeholder" src="data:image/svg+xml"#))
        // Presentation and export: no placeholder, the layout sits on the background color.
        #expect(!SlidesScaffold.document(for: title, in: deck).contains("placeholder"))
        #expect(Design.css(for: t).contains(".title-slide { background: var(--color-background); color: var(--color-text);"))
        #expect(Rules.standard.check(deck).isEmpty)
    }

    @Test func imageTheSlideReplacesThePlaceholder() {
        var slide = title
        slide.background = .image("welle.png")
        let deck = Deck(language: "de", slides: [slide], theme: theme("image"))
        let html = SlidesScaffold.document(for: slide, in: deck, placeholder: true)
        #expect(html.contains(#"<img class="background" src="media/welle.png" alt="">"#))
        #expect(!html.contains("placeholder"))
    }

    @Test func placeholderOnlyWoTheThemeAImageProvides() {
        let normal = Slide(id: "s", html: "<h2>S</h2>")
        let deck = Deck(language: "de", slides: [normal, title], theme: theme("image"))
        #expect(!SlidesScaffold.document(for: normal, in: deck, placeholder: true).contains("placeholder"))
        #expect(!SlidesScaffold.document(for: title, in: Deck(language: "de", slides: [title]), placeholder: true).contains("placeholder"))
    }

    @Test func themeProvidesAImageBefore() {
        #expect(theme("image").providesImageBefore(for: title))
        #expect(!Theme.standard.providesImageBefore(for: title))
    }

    // MARK: Name in the tab

    @Test func slideNamesTheBackgroundOfTheThemes() {
        #expect(theme("gradient").backgroundName(for: title) == "Title slide: Gradient")
        #expect(theme("image").backgroundName(for: title) == "Title slide: Image")
        #expect(theme("color", .color("#fff8e1")).backgroundName(for: title) == "Title slide: Color #fff8e1")
        #expect(Theme.standard.backgroundName(for: title) == "Title slide: Color Background")
        #expect(Theme.standard.backgroundName(for: Slide(id: "s", html: "<h2>S</h2>")) == "Color Background")
    }
}

@Suite("Color suggestions")
struct ColorSuggestionsTests {
    @Test func themeColorsAsReference() {
        let suggestions = Background.suggestions(for: .standard)
        #expect(suggestions.map(\.name) == ["Background", "Surface", "Accent", "Heading", "Text"])
        #expect(suggestions[2].value == "var(--color-accent)")
        #expect(suggestions[2].hex == RGBColor(css: Theme.standard.value("color-accent"))!.hex)
    }

    @Test func sameColorsOnlyOnce() {
        var t = Theme.standard
        t.values["color-heading"] = "#1B1B1F"
        t.values["color-text"] = "#1b1b1f"
        let suggestions = Background.suggestions(for: t)
        #expect(suggestions.count == 4)
        #expect(suggestions.last == .init(name: "Heading, Text", value: "var(--color-heading)", hex: "#1b1b1f"))
    }

    @Test func nameAValue() {
        #expect(Background.name(of: "var(--color-accent)", theme: .standard) == "Accent")
        #expect(Background.name(of: "#123456", theme: .standard) == "#123456")
    }
}
