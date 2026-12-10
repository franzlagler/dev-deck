import Foundation
import Testing
@testable import DevDeckCore

@Suite("Neue Tokens: Typografie, Linien, Code, Callouts")
struct NewTokensTests {
    private let new = [
        "font-weight-heading", "letter-spacing-heading", "line-height-text", "line-height-heading", "size-code",
        "color-border", "border-width", "color-code-background", "color-code-text",
        "color-info", "color-info-surface", "color-success", "color-success-surface",
        "color-warning", "color-warning-surface", "color-error", "color-error-surface",
    ]

    @Test func allSeventeenAreInSchema() {
        for name in new { #expect(TokenSchema.token(name) != nil, "\(name)") }
        #expect(TokenSchema.tokens.count == 57)  // plus „line-width“, „shadow-offset“, the border of code blocks and eight chart tokens
    }

    @Test func defaultsMatchThePreviousAppearance() {
        let t = Theme(name: "T")
        #expect(t.value("font-weight-heading") == "700")
        #expect(t.value("letter-spacing-heading") == "0em")
        #expect(t.value("line-height-text") == "1.4")
        #expect(t.value("line-height-heading") == "1.15")
        #expect(t.value("size-code") == "1")
        #expect(t.value("border-width") == "3px")
    }

    @Test func colorsInheritOfExistingTokens() {
        let t = Theme(name: "T", values: ["color-text-muted": "#333333", "color-surface": "#eeeeee", "color-text": "#111111"])
        #expect(t.value("color-border") == "#333333")
        #expect(t.value("color-code-background") == "#eeeeee")
        #expect(t.value("color-code-text") == "#111111")
        for variant in ["info", "success", "warning", "error"] {
            #expect(t.value("color-\(variant)-surface") == "#eeeeee", "\(variant)")
        }
        // Custom values take precedence.
        #expect(Theme(name: "T", values: ["color-border": "#000000"]).value("color-border") == "#000000")
        #expect(TokenSchema.token("color-border")?.inheritsOf == "color-text-muted")
    }

    @Test func standardHasTintedCallouts() {
        for variant in ["info", "success", "warning", "error"] {
            #expect(Theme.standard.value("color-\(variant)-surface") != Theme.standard.value("color-surface"), "\(variant)")
        }
        #expect(Rules.standard.check(Deck(language: "de", slides: [], theme: .standard)).isEmpty)
    }

    @Test func checkTheNewKinds() {
        let weight = TokenSchema.token("font-weight-heading")!
        #expect(weight.check("800") == nil)
        #expect(weight.check("750") != nil)
        #expect(weight.check("1000") != nil)
        let tracking = TokenSchema.token("letter-spacing-heading")!
        #expect(tracking.check("-0.02em") == nil)
        #expect(tracking.check("0") == nil)
        #expect(tracking.check("-0.5em") != nil)
        #expect(tracking.check("2px") != nil)
        let line = TokenSchema.token("line-height-text")!
        #expect(line.check("1.5") == nil)
        #expect(line.check("1.1") != nil)
        #expect(TokenSchema.token("line-height-heading")!.check("1.0") == nil)
        let code = TokenSchema.token("size-code")!
        #expect(code.check("0.85") == nil)
        #expect(code.check("1.4") != nil)
        let lineWidth = TokenSchema.token("lineWidth-width")!
        #expect(lineWidth.check("2px") == nil)
        #expect(lineWidth.check("0px") != nil)
        #expect(lineWidth.check("12px") != nil)
    }

    @Test func contrastPairs() {
        let pairs = TokenSchema.contrastPairs
        func has(_ v: String, _ h: String, _ m: Double) -> Bool {
            pairs.contains { $0.foreground == v && $0.background == h && $0.minimum == m }
        }
        #expect(has("color-border", "color-background", 3))
        #expect(has("color-code-text", "color-code-background", 4.5))
        for syntax in ["syntax-keyword", "syntax-string", "syntax-number", "syntax-function", "syntax-comment"] {
            #expect(has(syntax, "color-code-background", 4.5), "\(syntax)")
        }
        for v in ["info", "success", "warning", "error"] {
            #expect(has("color-text", "color-\(v)-surface", 4.5), "\(v)")
            #expect(has("color-link", "color-\(v)-surface", 4.5), "\(v)")
            #expect(has("color-heading", "color-\(v)-surface", 3), "\(v)")
            #expect(has("color-\(v)", "color-\(v)-surface", 3), "\(v)")
        }
    }

    @Test func darkCodeBlocksOnLighterSlide() {
        let t = Theme(name: "T", values: ["color-code-background": "#0e1116", "color-code-text": "#e6edf3",
                                         "syntax-keyword": "#ff7b9c", "syntax-string": "#a5e3a0", "syntax-number": "#f2c46d",
                                         "syntax-function": "#7cc4ff", "syntax-comment": "#8f99a5"])
        #expect(Rules.standard.check(Deck(language: "de", slides: [], theme: t)).isEmpty)
    }

    @Test func scaffoldUsesTheTokens() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains("font-family: var(--font-body); font-size: var(--size-md); line-height: var(--line-height-text);"))
        #expect(style.contains("h1, h2, h3, h4, h5, h6 { font-family: var(--font-heading); color: var(--color-heading); font-weight: var(--font-weight-heading); letter-spacing: var(--letter-spacing-heading); line-height: var(--line-height-heading);"))
        #expect(style.contains("pre { background: var(--color-code-background); color: var(--color-code-text);"))
        #expect(style.contains("pre, :not(pre) > code { font-size: max(24px, calc(1em * var(--size-code))); }"))
        #expect(style.contains("border: var(--border-width) solid var(--color-box-border)"))
        #expect(!style.contains("3px solid"))
    }

    @Test func frameOfBoxesAreOnlyDesign() {
        // Boxes delimit their surface; the border is decoration and needs no contrast (WCAG 1.4.11).
        // Arrows and dividing lines carry meaning and stay at 3 : 1 with --color-border.
        let token = TokenSchema.token("color-box-border")
        #expect(token?.inheritsOf == "color-border")
        #expect(Theme(name: "T", values: ["color-border": "#333333"]).value("color-box-border") == "#333333")
        #expect(!TokenSchema.contrastPairs.contains { $0.foreground == "color-box-border" })
        let dark = Theme(name: "T", values: ["color-background": "#2c2c2e", "color-text": "#dfdfe0", "color-text-muted": "#a3a3a8",
                                              "color-heading": "#ffffff", "color-link": "#5dd8ff", "color-surface": "#38383a",
                                              "color-border": "#8e8e93", "color-box-border": "#000000",
                                              "color-code-background": "#1f1f22"])
        #expect(Rules.standard.check(Deck(language: "de", slides: [], theme: dark)).filter { $0.message.contains("box-border") }.isEmpty)
        let style = SlidesScaffold.slidesStyle
        // The arrows are shapes in --color-border (formerly a bold text arrow in this color).
        #expect(style.contains(#"content: ""; position: absolute; background: var(--color-border);"#))
        #expect(style.contains("border-top: var(--line-width) solid var(--color-border)"))
    }

    @Test func groupsInEditor() {
        #expect(TokenSchema.token("font-weight-heading")?.group == .font)
        #expect(TokenSchema.token("letter-spacing-heading")?.group == .font)
        #expect(TokenSchema.token("line-height-text")?.group == .font)
        #expect(TokenSchema.token("border-width")?.group == .boxes)
        #expect(TokenSchema.token("color-code-background")?.group == .code)
        #expect(TokenSchema.token("color-warning-surface")?.group == .boxes)
    }
}
