import Foundation
import Testing
@testable import DevDeckCore

@Suite("Design scheme")
struct DesignSchemaTests {
    @Test func namesAreUniqueAndDefaultsValid() {
        let names = DesignSchema.options.map(\.name)
        #expect(Set(names).count == names.count)
        for option in DesignSchema.options where option.maxCharacter == nil {
            #expect(option.selection.contains { $0.value == option.defaultValue }, "\(option.name)")
            #expect(option.selection.count >= 2, "\(option.name)")
        }
        // Free characters remain the exception: only the agenda's bullet.
        #expect(DesignSchema.options.filter { $0.maxCharacter != nil }.map(\.name) == ["agenda-marker"])
    }

    @Test func rangesInFixedOrder() {
        #expect(DesignSchema.ranges == ["Titelfolie", "Titel + Inhalt", "Zwei Spalten", "Section", "Statement", "Agenda", "Diagramme"])
        for range in DesignSchema.ranges {
            #expect(!DesignSchema.options(in: range).isEmpty, "\(range)")
        }
    }
}

@Suite("Design in the Theme")
struct DesignInThemeTests {
    @Test func missingOrInvalidValuesUseTheStandard() {
        let theme = Theme(name: "T", design: ["section-background": "pink", "title-align": "start"])
        // Background: the default is color – for Section the accent, for the title slide the background color (ADR 0012).
        #expect(theme.design("section-background") == "color")
        #expect(theme.ownBackground("section-background") == .color("var(--color-accent)"))
        #expect(theme.design("title-align") == "start")
        #expect(theme.ownBackground("title-background") == .color("var(--color-background)"))
    }

    @Test func isStoredAndRead() throws {
        let theme = Theme(name: "T", design: ["agenda-numbers": "leading-zero"])
        let read = try JSONDecoder().decode(Theme.self, from: JSONEncoder().encode(theme))
        #expect(read == theme)
        #expect(read.design("agenda-numbers") == "leading-zero")
    }

    @Test func oldThemeWithoutDesign() throws {
        let json = ##"{"name":"Alt","identifier":"k","version":3,"values":{"color-text":"#111111"}}"##
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.designValues.isEmpty)
    }

    @Test func duplicateTakesOverTheDesign() throws {
        var library = ThemeLibrary()
        let original = library.new(name: "A")
        var edited = original
        edited.designValues["title-align"] = "start"
        try library.save(edited)
        let copy = try library.duplicate(original.identifier, name: "B")
        #expect(copy.design("title-align") == "start")
    }
}

@Suite("Design as CSS")
struct DesignCSSTests {
    private func css(_ values: [String: String] = [:]) -> String {
        Design.css(for: Theme(name: "T", design: values))
    }

    @Test func fontWeightOfTitleSlideAndSection() {
        for prefix in ["title", "section"] {
            let option = DesignSchema.option("\(prefix)-weight")
            #expect(option?.selection.map(\.value) == ["theme", "400", "500", "600", "700", "800"])
            #expect(option?.defaultValue == "theme")
        }
        // Default: the weight of the headings from the Theme, no own value in the CSS.
        #expect(!css([:]).contains(".title-slide h2 { font-weight"))
        #expect(css(["title-weight": "400"]).contains(".title-slide h2 { font-weight: 400; }"))
        #expect(css(["section-weight": "800"]).contains(".section h2 { font-weight: 800; }"))
        #expect(Theme(name: "T", design: ["title-weight": "900"]).design("title-weight") == "theme")
    }

    @Test func standardMatchesThePreviousAppearance() {
        let style = css()
        #expect(style.contains(".section { background: var(--color-accent); color: var(--color-on-accent);"))
        #expect(style.contains(".title-slide { background: var(--color-background); color: var(--color-text); align-items: center; text-align: center; justify-content: center; }"))
        #expect(style.contains(".section { background: var(--color-accent); color: var(--color-on-accent); align-items: flex-start; text-align: left; justify-content: center; }"))
    }

    @Test func titleSlideLinksBottomOnAccent() {
        let style = css(["title-background": "accent", "title-align": "start", "title-valign": "bottom"])
        #expect(style.contains(".title-slide { background: var(--color-accent); color: var(--color-on-accent); align-items: flex-start; text-align: left; justify-content: flex-end; }"))
        #expect(style.contains(".title-slide h2 { color: var(--color-on-accent);"))
    }

    @Test func titleSize() {
        #expect(css(["statement-size": "4xl"]).contains(".statement h2 { color: var(--color-heading); font-size: var(--size-4xl); }"))
    }

    @Test func eyebrowColorAndFontSeparate() {
        #expect(css().contains(".section > p:first-child, .section > .box > p:first-child { color: var(--color-on-accent); font-family: inherit; }"))
        #expect(css(["section-kicker-color": "accent", "section-kicker-font": "code", "section-background": "background"])
            .contains(".section > p:first-child, .section > .box > p:first-child { color: var(--color-accent); font-family: var(--font-code); }"))
        #expect(css(["section-kicker-color": "muted", "section-background": "surface"])
            .contains(".section > p:first-child, .section > .box > p:first-child { color: var(--color-text-muted);"))
        #expect(DesignSchema.option("section-kicker-color")?.label == "Farbe der Dachzeile")
        #expect(DesignSchema.option("section-kicker-font")?.label == "Schrift der Dachzeile")
    }

    @Test func oldEyebrowsOptionIsAdopted() throws {
        for (alt, color, font) in [("accent", "accent", "text"), ("code", "text", "code"), ("text", "text", "text")] {
            let json = #"{"name":"T","identifier":"k","values":{},"design":{"section-kicker":"\#(alt)"}}"#
            let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
            #expect(theme.design("section-kicker-color") == color, "\(alt)")
            #expect(theme.design("section-kicker-font") == font, "\(alt)")
            #expect(theme.designValues["section-kicker"] == nil)
        }
    }

    @Test func agendaNumbers() {
        #expect(css().contains(#"content: counter(agenda) "." / """#))
        #expect(css(["agenda-numbers": "leading-zero"]).contains(#"content: counter(agenda, decimal-leading-zero) / """#))
        #expect(css(["agenda-numbers": "dash"]).contains(#"content: "–" / """#))
        let accent = css(["agenda-number-color": "accent", "agenda-number-font": "code"])
        #expect(accent.contains("color: var(--color-accent)"))
        #expect(accent.contains("font-family: var(--font-code)"))
    }

    @Test func ownBullet() {
        let style = css(["agenda-numbers": "custom", "agenda-marker": "▸"])
        #expect(style.contains(#"content: "▸" / """#))
    }

    @Test func ownCharacterIsChecked() {
        #expect(Theme(name: "T", design: ["agenda-marker": "✦"]).design("agenda-marker") == "✦")
        #expect(Theme(name: "T", design: ["agenda-marker": " → "]).design("agenda-marker") == "→")
        for invalid in ["", "abcdefghijklm", #"x" } body { color: red"#, "a\\b", "<b>", "a;b", "a\nb"] {
            #expect(Theme(name: "T", design: ["agenda-marker": invalid]).design("agenda-marker") == "→", "\(invalid)")
        }
    }

    @Test func twoColumns() {
        // The gap is fixed (ADR 0047): a stored value is ignored.
        #expect(!css(["split-gap": "wide"]).contains("gap: calc(var(--space-gap) * 1.5)"))
        #expect(css(["split-gap": "wide"]).contains("gap: var(--space-gap);"))
        #expect(!css().contains("border-left"))
    }

    @Test func columnsWithoutDivider() throws {
        // The divider line between columns no longer exists; older Themes lose the setting on loading.
        #expect(DesignSchema.option("split-divider") == nil)
        #expect(!css(["split-divider": "on"]).contains("::before { content: \"\"; position: absolute; top: 0; bottom: 0; left: calc("))
        let json = ##"{"name":"Alt","identifier":"k","design":{"split-divider":"on","split-gap":"wide"}}"##
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.designValues == ["split-gap": "wide"])
    }

    @Test func colorTheBullet() {
        #expect(css(["agenda-number-color": "text"]).contains(".agenda > li::before { content: counter(agenda) \".\" / \"\"; color: var(--color-text);"))
        #expect(css(["agenda-number-color": "muted"]).contains("color: var(--color-text-muted); font-family"))
        #expect(DesignSchema.option("agenda-number-color")?.label == "Farbe")
        #expect(DesignSchema.option("agenda-numbers")?.label == "Zählweise")
    }

    @Test func onlyTokensNoFixedColorsOrTransform() {
        let all = DesignSchema.options.flatMap { option in option.selection.map { (option.name, $0.value) } }
        for (name, value) in all {
            let style = css([name: value])
            // Color and gradient as the background of a Vorlage also use only Token references without their own colors (ADR 0012).
            #expect(TokenColorsRule.colorLiterals(inCSS: style).isEmpty, "\(name)=\(value)")
            #expect(!style.contains("transform"), "\(name)=\(value)")
            #expect(!style.contains("animation"), "\(name)=\(value)")
        }
    }

    @Test func areInInScaffoldAndInExport() {
        let theme = Theme(name: "T", design: ["title-align": "start"])
        let slide = Slide(id: "s", html: "<h2>S</h2>")
        let deck = Deck(language: "de", slides: [slide], theme: theme)
        let document = SlidesScaffold.document(for: slide, in: deck)
        #expect(document.contains("align-items: flex-start; text-align: left"))
        // The design comes after the base style and thus wins.
        #expect(document.range(of: ".title-slide { background")!.lowerBound > document.range(of: "section[aria-roledescription] {")!.lowerBound)
        #expect(HTMLExport.style(theme).contains("align-items: flex-start; text-align: left"))
    }

    @Test func agendaKeepsTheirListAnnouncement() {
        let slide = Slide(id: "a", html: #"<h2>Agenda</h2><ol class="agenda"><li>A</li></ol>"#)
        #expect(SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide])).contains(#"<ol class="agenda" role="list">"#))
    }
}

@Suite("Contrast of the design")
struct DesignContrastTests {
    private func findings(_ values: [String: String], colors: [String: String] = [:]) -> [Finding] {
        let theme = Theme(name: "T", values: colors, design: values)
        return Rules.standard.check(Deck(language: "de", slides: [], theme: theme)).filter { $0.rule == .contrast }
    }

    @Test func defaultThemeHasNoFindings() {
        for option in DesignSchema.options {
            for choice in option.selection {
                let found = findings([option.name: choice.value])
                // Dachzeile in accent color on an accent area is the only unreadable single choice in the default.
                if option.name == "section-kicker-color", choice.value == "accent" { continue }
                #expect(found.isEmpty, "\(option.name)=\(choice.value): \(found.map(\.message))")
            }
        }
    }

    @Test func areaBringsTheirPairWith() {
        let pairs = Theme(name: "T", design: ["section-background": "surface"]).contrastPairs
        #expect(pairs.contains { $0.foreground == "color-heading" && $0.background == "color-surface" })
    }

    @Test func kickerInAccentOnAccentSurfaceIsFinding() {
        let found = findings(["section-kicker-color": "accent"])
        #expect(found.count == 1)
        #expect(found.first?.message.contains("Section") == true)
    }

    @Test func agendaNumbersInAccentAreChecked() {
        let light = ["color-accent": "#d0d8ff"]
        #expect(findings([:], colors: light).isEmpty == false)  // on-accent on a light accent
        let numbers = findings(["agenda-number-color": "accent"], colors: ["color-accent": "#9db0ff", "color-on-accent": "#000000"])
        #expect(numbers.contains { $0.message.contains("Agenda") })
    }

    @Test func noPairDuplicate() {
        let pairs = Theme(name: "T", design: ["title-background": "background"]).contrastPairs
        let key = pairs.map { "\($0.foreground)|\($0.background)" }
        #expect(Set(key).count == key.count)
    }
}

@Suite("Agent sees the design")
struct AgentDesignTests {
    @Test func themeReadNamesDesign() {
        var deck = Deck(language: "de", slides: [], theme: Theme(name: "T", design: ["agenda-numbers": "dash"]))
        var w = AgentTools()
        let result = w.runFrom(name: "theme_read", input: [:], deck: &deck)
        #expect(result.content["design"]?["agenda-numbers"]?.text == "dash")
    }
}

@Suite("Sample slides of the design")
struct DesignMasterSlidesTests {
    @Test func everyRangeHasASampleSlideWithoutFindings() {
        for range in DesignSchema.ranges {
            let slide = DesignSchema.sampleSlide(for: range)
            #expect(Rules.standard.check(slide).isEmpty, "\(range)")
            #expect(slide.slideTitle != nil, "\(range)")
        }
    }

    @Test func sampleSlideShowsTheRange() {
        #expect(DesignSchema.sampleSlide(for: "Section").slideType == .section)
        #expect(DesignSchema.sampleSlide(for: "Agenda").slideType == .agenda)
        #expect(DesignSchema.sampleSlide(for: "Agenda").html.contains("<ol>") && DesignSchema.sampleSlide(for: "Agenda").html.contains("<p>"))
        #expect(DesignSchema.sampleSlide(for: "Titel + Inhalt").html.contains("<hgroup>"))
        #expect(DesignSchema.sampleSlide(for: "Titel + Inhalt").html.contains("<ul>"))
        #expect(DesignSchema.sampleSlide(for: "Zwei Spalten").html.contains(#"class="columns""#))
    }
}
