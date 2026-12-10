import Testing
@testable import DevDeckCore

@Suite("Rule “Contrast in the theme” – contrast of the theme tokens")
struct ContrastRuleTests {
    private func findings(_ values: [String: String]) -> [Finding] {
        Rules.standard.check(Deck(language: "de", slides: [], theme: Theme(name: "T", values: values)))
    }

    @Test func standardThemeHasNoFinding() {
        #expect(findings([:]).isEmpty)
    }

    @Test func toWeakTextIsDeckFinding() {
        let b = findings(["color-text": "#999999"])
        #expect(b.map(\.rule) == [.contrast, .contrast])  // on background and on surface
        #expect(b.allSatisfy { $0.concernsDeck })
        #expect(b.first?.message.hasPrefix("Theme: Text on ") == true)
        #expect(b.first?.message.contains("4.5") == true)
    }

    @Test func headingNeedsOnly3To1() {
        // #8a8a8a on white ≈ 3.5 : 1 and on the surface ≈ 3.2 : 1 – enough for headings, not for body text.
        // (Headings in callouts sit on the surface.)
        #expect(findings(["color-heading": "#8a8a8a"]).isEmpty)
        #expect(!findings(["color-heading": "#a0a0a0"]).isEmpty)
    }

    @Test func textOnAccent() {
        #expect(findings(["color-accent": "#ffcc00", "color-on-accent": "#ffffff"]).map(\.rule) == [.contrast])
    }
}

@Suite("Rule “Colors from the theme” – slide colors only from tokens")
struct TokenColorsRuleTests {
    private func rules(_ content: String) -> [RuleID] {
        Rules.standard.check(Slide(id: "s", html: "<h2>Titel</h2>\n" + content)).map(\.rule).filter { $0 != .paragraphs }
    }

    private func steps(_ content: String) -> [Finding.Step] {
        Rules.standard.check(Slide(id: "s", html: "<h2>Titel</h2>\n" + content)).filter { $0.rule == .tokenColors }.map(\.step)
    }

    @Test func fixedColorsAreOnlyAHint() {
        // ADR 0040: the contrast of fixed colors is not guaranteed, but not a violation – wherever the color appears.
        #expect(steps(#"<p style="color: #333">x</p>"#) == [.toCheck])
        #expect(steps(#"<p style="background-color: rgb(200, 0, 0)">x</p>"#) == [.toCheck])
        #expect(steps("<style>p { color: #333; }</style>") == [.toCheck])
        #expect(steps(##"<svg><title>t</title><rect fill="#ff0000"/></svg>"##) == [.toCheck])
    }

    @Test func multiplePlacesGiveAHint() {
        #expect(steps(#"<style>p { color: #333; }</style><p style="color: red">x</p>"#) == [.toCheck])
    }

    @Test func tokenColorsAreAllowed() {
        #expect(rules("<style>p { color: var(--color-text-muted); background: var(--color-surface); }</style>").isEmpty)
        #expect(rules(#"<p style="color: var(--color-link)">x</p>"#).isEmpty)
    }

    @Test func keywordsWithoutOwnColorAreAllowed() {
        #expect(rules("<style>p { color: inherit; border-color: currentColor; background: transparent; }</style>").isEmpty)
    }

    @Test func fixedColorsAreFinding() {
        #expect(rules("<style>p { color: #333; }</style>") == [.tokenColors])
        #expect(rules(#"<p style="background-color: rgb(200, 0, 0)">x</p>"#) == [.tokenColors])
        #expect(rules("<style>.box { border: 2px solid red; }</style>") == [.tokenColors])
        #expect(rules("<style>p { color: hsl(0 50% 50%); }</style>") == [.tokenColors])
    }

    @Test func transparencyFromTokenIsFinding() {
        #expect(rules("<style>p { color: color-mix(in srgb, var(--color-text) 60%, transparent); }</style>") == [.tokenColors])
    }

    @Test func ownVariableWithFixedColorIsFinding() {
        #expect(rules("<style>:root { --meine-farbe: #ff0000; }</style>") == [.tokenColors])
    }

    @Test func inlineSVGWithFixedColorIsFinding() {
        #expect(rules(##"<svg aria-hidden="true"><rect fill="#e33"/></svg>"##) == [.tokenColors])
        #expect(rules(#"<svg aria-hidden="true"><rect fill="var(--color-accent)" stroke="currentColor"/><path fill="none"/></svg>"#).isEmpty)
    }

    @Test func idSelectorsAndTextsAreNoColors() {
        #expect(rules("<style>#add { font-weight: bold; } p::before { content: \"#fff red\"; }</style>").isEmpty)
        #expect(rules("<p>Die Farbe #fff ist weiß und red ist rot.</p>").isEmpty)
        #expect(rules("<style>p { background: url(\"bild-#fff.png\"); }</style>").isEmpty)
    }

    @Test func multipleColorsAFinding() {
        #expect(rules("<style>p { color: #111; background: #eee; }</style>") == [.tokenColors])
    }

    @Test func deprecatedFontColor() {
        #expect(rules(#"<font color="red">x</font>"#) == [.tokenColors])
    }
}
