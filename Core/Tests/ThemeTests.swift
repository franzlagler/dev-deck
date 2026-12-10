import Foundation
import Testing
@testable import DevDeckCore

@Suite("token-schema")
struct TokenSchemaTests {
    @Test func containsTheAgreedTokens() {
        let names = TokenSchema.tokens.map(\.name)
        #expect(names == [
            "color-background", "color-text", "color-text-muted", "color-heading", "color-link",
            "color-surface", "color-accent", "color-on-accent",
            "color-border", "color-box-border",
            "font-body", "font-heading", "font-code",
            "font-weight-heading", "letter-spacing-heading", "line-height-heading", "line-height-text",
            "size-base", "size-scale", "size-code",
            "space-slide", "space-block", "space-gap", "space-box-y", "space-box-x",
            "radius", "radius-small", "border-width", "line-width", "shadow-offset",
            "color-code-background", "color-code-text", "color-code-border", "code-border-width",
            "syntax-keyword", "syntax-string", "syntax-number", "syntax-function", "syntax-comment",
            "callout-style", "color-info", "color-info-surface", "color-success", "color-success-surface",
            "color-warning", "color-warning-surface", "color-error", "color-error-surface",
            "color-chart-grid", "color-chart-border", "color-chart-1", "color-chart-2", "color-chart-3",
            "color-chart-4", "color-chart-5", "color-chart-6", "table-lines-weight",
        ])
        #expect(Set(names).count == names.count)
    }

    @Test func groupYieldsItselfFromThePrefix() {
        #expect(TokenSchema.token("color-text")?.group == .colors)
        #expect(TokenSchema.token("size-scale")?.group == .sizes)
        #expect(TokenSchema.token("space-gap")?.group == .spacing)
        #expect(TokenSchema.token("radius")?.group == .boxes)
    }

    @Test func everyDefaultValueIsValid() {
        for token in TokenSchema.tokens {
            #expect(token.check(token.defaultValue) == nil, "\(token.name)")
        }
    }

    @Test func contrastPairsReferOnColorTokens() {
        for pair in TokenSchema.contrastPairs {
            #expect(TokenSchema.token(pair.foreground)?.kind == .color)
            #expect(TokenSchema.token(pair.background)?.kind == .color)
        }
        #expect(TokenSchema.contrastPairs.contains { $0.foreground == "color-heading" && $0.minimum == 3 })
        #expect(TokenSchema.contrastPairs.contains { $0.foreground == "color-on-accent" && $0.background == "color-accent" && $0.minimum == 4.5 })
        for syntax in ["syntax-keyword", "syntax-string", "syntax-number", "syntax-function", "syntax-comment"] {
            // Code sits on a background of its own (which takes the surface when it has no value of its own).
            #expect(TokenSchema.contrastPairs.contains { $0.foreground == syntax && $0.background == "color-code-background" && $0.minimum == 4.5 }, "\(syntax)")
        }
    }

    @Test func valueCheck() {
        let color = TokenSchema.token("color-text")!
        #expect(color.check("#123456") == nil)
        #expect(color.check("blue") != nil)
        let size = TokenSchema.token("size-base")!
        #expect(size.check("40px") == nil)
        #expect(size.check("20px") != nil)      // below 24px
        #expect(size.check("2em") != nil)
        let radius = TokenSchema.token("radius")!
        #expect(radius.check("0px") == nil)
        #expect(radius.check("12px") == nil)
        #expect(radius.check("round") != nil)
        let font = TokenSchema.token("font-body")!
        #expect(font.check("Inter, sans-serif") == nil)
        #expect(font.check("  ") != nil)
        #expect(font.check("x; color: red") != nil) // no CSS injection
    }
}

@Suite("Theme")
struct ThemeTests {
    @Test func standardThemeSatisfiesAllContrastPairs() {
        let theme = Theme.standard
        for pair in TokenSchema.contrastPairs {
            let v = RGBColor(css: theme.value(pair.foreground))!
            let h = RGBColor(css: theme.value(pair.background))!
            #expect(v.contrast(to: h) >= pair.minimum, "\(pair.foreground) auf \(pair.background)")
        }
    }

    @Test func missingTokenGetsDefaultValue() {
        let theme = Theme(name: "Alt", values: ["color-text": "#111111"])
        #expect(theme.value("color-text") == "#111111")
        #expect(theme.value("color-background") == TokenSchema.token("color-background")!.defaultValue)
    }

    @Test func cssContainsAllTokensInSchemaOrder() {
        let css = Theme(name: "X", values: ["color-text": "#111111"]).css
        #expect(css.hasPrefix(":root {"))
        #expect(css.contains("--color-text: #111111;"))
        let positions = TokenSchema.tokens.compactMap { css.range(of: "--\($0.name):")?.lowerBound }
        #expect(positions.count == TokenSchema.tokens.count)
        #expect(positions == positions.sorted())
    }

    @Test func invalidValueWorksNotIntoCSS() {
        let css = Theme(name: "X", values: ["font-body": "x; } body { display:none"]).css
        #expect(!css.contains("display:none"))
        #expect(css.contains("--font-body: \(TokenSchema.token("font-body")!.defaultValue);"))
    }

    @Test func oldSpaceValueIsAdopted() throws {
        let json = #"{"name":"Alt","schemaVersion":1,"values":{"space":"64px"}}"#
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.value("space-slide") == "64px")
        #expect(theme.values["space"] == nil)
    }

    @Test func ownNewValueHasPrecedence() throws {
        let json = #"{"name":"Alt","schemaVersion":1,"values":{"space":"64px","space-slide":"80px"}}"#
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.value("space-slide") == "80px")
    }

    @Test func unknownTokensAreIgnored() {
        let theme = Theme(name: "X", values: ["color-zukunft": "#123456"])
        #expect(!theme.css.contains("color-zukunft"))
    }
}

@Suite("Theme in the deck package")
struct ThemePackageTests {
    @Test func themeIsStoredAndRead() throws {
        var deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        deck.theme = Theme(name: "Firma", values: ["color-accent": "#004488"])
        let package = try deck.package()
        #expect(package.fileWrappers?["theme.json"] != nil)
        #expect(try Deck(package: package) == deck)
    }

    @Test func deckWithoutThemeGetsStandard() throws {
        let manifest = #"{"language":"de","slides":["a"]}"#
        let package = FileWrapper(directoryWithFileWrappers: [
            "manifest.json": FileWrapper(regularFileWithContents: Data(manifest.utf8)),
            "slides": FileWrapper(directoryWithFileWrappers: ["a.html": FileWrapper(regularFileWithContents: Data("<h2>A</h2>".utf8))]),
        ])
        #expect(try Deck(package: package).theme == .standard)
    }

    @Test func newDeckHasStandardTheme() {
        #expect(Deck.new(language: "de").theme == .standard)
    }
}

@Suite("Light or dark")
struct LightDarkTests {
    @Test func byTheBackground() {
        #expect(!Theme.standard.isDark)
        #expect(ThemeLibrary.bundled.first { $0.identifier == "editor" }?.isDark == true)
        #expect(Theme(name: "T", values: ["color-background": "#1c1c1e"]).isDark)
        #expect(!Theme(name: "T", values: ["color-background": "#f2f2f7"]).isDark)
    }
}
