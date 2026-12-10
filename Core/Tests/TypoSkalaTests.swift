import Foundation
import Testing
@testable import DevDeckCore

@Suite("typo-scale")
struct TypoScaleTests {
    @Test func ratioOnlyFromTheSelection() {
        let scale = TokenSchema.token("size-scale")!
        #expect(scale.kind == .ratio)
        #expect(scale.defaultValue == "1.333")
        for valid in ["1.2", "1.25", "1.333", "1.5"] { #expect(scale.check(valid) == nil, "\(valid)") }
        for invalid in ["1.3", "2", "1", "x", ""] { #expect(scale.check(invalid) != nil, "\(invalid)") }
        // Named after the effect, not after musical intervals (ADR 0018).
        #expect(TypoScale.ratios.map(\.name) == ["Dezent", "Ausgewogen", "Deutlich", "Kräftig"])
    }

    @Test func stepsInTShirtSizes() {
        #expect(SizeStep.allCases.map(\.rawValue) == ["sm", "md", "lg", "xl", "2xl", "3xl", "4xl"])
        #expect(SizeStep.allCases.allSatisfy { $0.rawValue.count >= 2 })
        #expect(SizeStep.xxl.token == "--size-2xl")
        #expect(SizeStep.xxl.className == "size-2xl")
    }

    @Test func stepsOfTheDefaults() {
        let t = Theme.standard
        #expect(SizeStep.allCases.map { Int(t.size($0).rounded()) } == [30, 40, 53, 71, 95, 126, 169])
    }

    @Test func allGrowsWithTheBaseSize() {
        let t = Theme(name: "T", values: ["size-base": "32px", "size-scale": "1.25"])
        #expect(t.size(.md) == 32)
        #expect(t.size(.lg) == 40)
        #expect(t.size(.xl) == 50)
        #expect(t.size(.xxl) == 62.5)
        #expect(t.size(.sm) == 25.6)
    }

    @Test func noStepBelow24px() {
        let t = Theme(name: "T", values: ["size-base": "24px", "size-scale": "1.5"])
        #expect(t.size(.sm) == 24)
        #expect(t.size(.md) == 24)
    }

    @Test func cssNamesOnlySteps() {
        let css = Theme(name: "T", values: ["size-base": "32px", "size-scale": "1.25"]).css
        #expect(css.contains("--size-base: 32px;"))
        #expect(css.contains("--size-scale: 1.25;"))
        #expect(css.contains("--size-sm: 25.6px;"))
        #expect(css.contains("--size-md: 32px;"))
        #expect(css.contains("--size-lg: 40px;"))
        #expect(css.contains("--size-xl: 50px;"))
        #expect(css.contains("--size-2xl: 62.5px;"))
        #expect(css.contains("--size-3xl: 78.1px;"))
        #expect(css.contains("--size-4xl: 97.7px;"))
        // No size belongs to an element (ADR 0018).
        for alt in ["--size-text", "--size-h1", "--size-h2", "--size-h3"] { #expect(!css.contains(alt), "\(alt)") }
    }

    @Test func oldIndividualSizesAreConverted() throws {
        // Former default: text 40, Folientitel 88 → (88/40)^(1/3) ≈ 1.30 → nearest ratio 1.333.
        let json = #"{"name":"Alt","identifier":"k","values":{"size-text":"36px","size-h1":"80px","size-h2":"56px","size-h3":"44px"}}"#
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.values["size-base"] == "36px")
        #expect(theme.values["size-scale"] == "1.333")
        for alt in ["size-text", "size-h1", "size-h2", "size-h3"] { #expect(theme.values[alt] == nil, "\(alt)") }
    }

    @Test func conversionChoosesTheNextRatio() {
        #expect(TypoScale.nextRatio(text: 40, h1: 78) == "1.25")
        #expect(TypoScale.nextRatio(text: 40, h1: 69) == "1.2")
        #expect(TypoScale.nextRatio(text: 30, h1: 101) == "1.5")
    }

    @Test func onlyTextSizeWithoutTitleKeepsTheStandard() throws {
        let json = #"{"name":"Alt","identifier":"k","values":{"size-text":"44px"}}"#
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.values["size-base"] == "44px")
        // Former default title 88px to 44px → 2^(1/3) ≈ 1.26 → 1.25.
        #expect(theme.values["size-scale"] == "1.25")
    }

    @Test func agentProvidesTheDerivedSizes() {
        var deck = Deck(language: "de", slides: [])
        var w = AgentTools()
        let result = w.runFrom(name: "theme_read", input: [:], deck: &deck)
        // Slides are styled via classes (ADR 0019): the agent sees the size classes with their pixel values.
        let sizes = result.content["size_classes"]
        #expect(sizes?["size-2xl"]?.text == "94.8px")
        #expect(sizes?["size-md"]?.text == "40px")
        #expect(result.content["font_sizes"] == nil)
        #expect(result.content["tokens"]?.list?.first?["usage"] == nil)
    }
}

@Suite("Mitwachsen mit dem Titel")
struct GrowAlongTests {
    private func css(_ values: [String: String] = [:]) -> String {
        Design.css(for: Theme(name: "T", design: values))
    }

    @Test func subtitleTheTitleSlideGrowsWith() {
        // Default 3xl → subtitle md (one notch smaller than before); each step more for the title raises it by one step, never below md.
        #expect(css().contains(".title-slide hgroup > p { font-size: var(--size-md); }"))
        #expect(css(["title-size": "4xl"]).contains(".title-slide hgroup > p { font-size: var(--size-lg); }"))
        #expect(css(["title-size": "2xl"]).contains(".title-slide hgroup > p { font-size: var(--size-md); }"))
    }

    @Test func titleAndSubtitleHaveNoAdditionalGap() {
        #expect(SlidesScaffold.slidesStyle.contains("hgroup > h2 { margin-bottom: 0; }"))
    }

    @Test func eyebrowGrowsWithTheSectionTitle() {
        #expect(css(["section-size": "4xl"]).contains(".section > p:first-child, .section > .box > p:first-child { font-size: var(--size-xl); }"))
    }

    @Test func subtitleOrdinarySlidesGrowsWithTheSlideTitle() {
        #expect(css().contains("section[aria-roledescription] > hgroup > p { font-size: var(--size-md); }"))
        // The fixed size applies even with a stored value (ADR 0047).
        #expect(css(["content-title-size": "3xl"]).contains("section[aria-roledescription] > hgroup > p { font-size: var(--size-md); }"))
    }

    @Test func nestedListenAreAlwaysSmaller() {
        // Fixed (ADR 0047): one step smaller per level, even if an older Theme saved „gleich groß“.
        for values in [[:], ["nested-lists": "same"]] {
            #expect(css(values).contains("li > ul, li > ol { font-size: max(24px, calc(1em / var(--size-scale))); }"))
        }
        #expect(DesignSchema.option("nested-lists")?.fixed == true)
    }
}

@Suite("Titelgrößen als Größenstufen")
struct TitleSizesTests {
    private func css(_ values: [String: String] = [:]) -> String {
        Design.css(for: Theme(name: "T", design: values))
    }

    @Test func titleSizesAreSteps() {
        for name in ["title-size", "content-title-size", "section-size", "statement-size"] {
            #expect(DesignSchema.option(name)?.selection.map(\.value) == ["2xl", "3xl", "4xl"], "\(name)")
        }
        #expect(DesignSchema.option("content-title-size")?.defaultValue == "2xl")
        #expect(DesignSchema.option("statement-size")?.defaultValue == "3xl")
    }

    @Test func titleLieOnTheScale() {
        #expect(css().contains(".statement h2 { color: var(--color-heading); font-size: var(--size-3xl); }"))
        #expect(css(["statement-size": "4xl"]).contains(".statement h2 { color: var(--color-heading); font-size: var(--size-4xl); }"))
        #expect(css().contains("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup > h2 { font-size: var(--size-2xl); }"))
    }

    @Test func earlierTitleSizesAreAdopted() throws {
        let json = #"{"name":"Alt","identifier":"k","design":{"title-size":"m","statement-size":"l","section-size":"xl","content-title-size":"l","title-align":"start"}}"#
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.designValues["title-size"] == "2xl")
        #expect(theme.designValues["statement-size"] == "3xl")
        #expect(theme.designValues["section-size"] == "4xl")
        #expect(theme.designValues["content-title-size"] == "3xl")
        #expect(theme.designValues["title-align"] == "start")
    }
}

@Suite("Größenklassen")
struct SizeClassesTests {
    @Test func eachStepIsAClassName() {
        let style = SlidesScaffold.slidesStyle
        for step in SizeStep.allCases {
            #expect(style.contains(".\(step.className) { font-size: var(\(step.token)) !important;"), "\(step.rawValue)")
        }
        // Large steps get the line height of the headings, small ones that of body text.
        #expect(style.contains(".size-md { font-size: var(--size-md) !important; line-height: var(--line-height-text) !important; }"))
        #expect(style.contains(".size-2xl { font-size: var(--size-2xl) !important; line-height: var(--line-height-heading) !important; }"))
    }

    @Test func elementsGetStepsInScaffold() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains("font-size: var(--size-md);"))
        #expect(style.contains("h2 { font-size: var(--size-2xl); }"))
        #expect(style.contains("h3 { font-size: var(--size-xl); }"))
        #expect(style.contains("h4 { font-size: var(--size-lg); }"))
        for alt in ["--size-text", "--size-h1", "--size-h2", "--size-h3"] { #expect(!style.contains(alt), "\(alt)") }
    }

    @Test func earlierSizesInSlidesAreRenamed() {
        let alt = #"<p style="font-size: var(--size-h2)">A</p><style>.x { font-size: var(--size-h1); } .y { font-size: var(--size-text); }</style><h4 style="font-size:var(--size-h3)">B</h4>"#
        #expect(Classes.migrated(alt) == #"<p style="font-size: var(--size-xl)">A</p><style>.x { font-size: var(--size-2xl); } .y { font-size: var(--size-md); }</style><h4 style="font-size:var(--size-lg)">B</h4>"#)
        // In text and code everything stays as it is.
        let code = "<pre><code class=\"language-css\">h1 { font-size: var(--size-h1); }</code></pre>"
        #expect(Classes.migrated(code) == code)
    }

    @Test func agentKnowsTheSteps() {
        let prompt = AgentContext.systemPrompt
        #expect(prompt.contains(#"class="size-2xl""#))
        #expect(!prompt.contains("size-h1"))
        // Tokens are internal (ADR 0019): the guidelines name no var(--…) for slides.
        #expect(!prompt.contains("var(--"))
    }
}
