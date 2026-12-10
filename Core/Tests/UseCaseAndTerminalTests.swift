import Foundation
import Testing
@testable import DevDeckCore

/// Further built-in Themes: Use Case (case studies, architecture) and Terminal (live coding).
@Suite("Use case and terminal")
struct UseCaseAndTerminalTests {
    @Test func inTheLibrary() {
        #expect(Array(ThemeLibrary.fixed.map(\.identifier).prefix(4)) == [ThemeLibrary.standardIdentifier, "editor", "usecase", "terminal"])
        #expect(Array(ThemeLibrary.fixed.map(\.name).prefix(4)) == ["Light", "Dark", "Use Case", "Terminal"])
        for identifier in ["usecase", "terminal"] { #expect(ThemeLibrary.isFixed(identifier)) }
        // Papier is replaced by Use Case.
        #expect(!ThemeLibrary.isFixed("papier"))
    }

    @Test func useCasePlainWithThickFrameAndHardShadow() {
        let u = ThemeLibrary.usecase
        // Bold, tight titles and strong text in SF Pro, nothing thin.
        #expect(u.value("font-heading").hasPrefix("\"Inter\""))
        #expect(u.value("font-body").hasPrefix("\"Inter\""))
        #expect(u.value("font-weight-heading") == "800")
        #expect(u.value("size-base") == "48px")
        // Tight lines: thick type needs less spacing.
        #expect(u.value("line-height-text") == "1.3")
        // Slightly yellowish background, ink for text, heading, accent and border: accents set the borders.
        #expect(u.value("color-background") == "#fbf4d6")
        #expect(!u.isDark)
        #expect(u.value("color-accent") == u.value("color-heading") && u.value("color-border") == u.value("color-heading"))
        #expect(u.value("color-box-border") == u.value("color-heading"))
        // Square, 6 px thick borders and lines, hard shadow, callouts with borders.
        #expect(u.value("radius") == "0px" && u.value("radius-small") == "0px")
        #expect(u.value("border-width") == "6px" && u.value("line-width") == "6px" && u.value("code-border-width") == "6px")
        #expect(u.value("shadow-offset") == "12px")
        #expect(u.value("callout-style") == CalloutStyle.frame.value)
        // Boxes without fill: the surface is the background.
        #expect(u.value("color-surface") == u.value("color-background"))
        // Title left-aligned at the bottom, title slide without color surface.
        #expect(u.design("title-align") == "start" && u.design("title-valign") == "bottom")
        #expect(u.ownBackground("title-background") == .color("var(--color-background)"))
        #expect(u.version == 1)
    }

    @Test func terminalGreenModern() {
        let t = ThemeLibrary.terminal
        #expect(t.value("font-heading").hasPrefix("\"JetBrains Mono\""))
        #expect(t.value("font-body").hasPrefix("\"Inter\""))
        #expect(t.value("color-accent") == "#5fd38a")
        #expect(t.isDark)
        #expect(t.design("agenda-marker") == "❯")
        // Square like a terminal, callouts with stripes (version 2).
        #expect(t.value("radius") == "0px" && t.value("radius-small") == "0px" && t.value("callout-style") == CalloutStyle.stripe.value)
        #expect(t.version == 1)
    }

    @Test func namesTranslated() {
        Localization.$overwritten.withValue("en") {
            #expect(ThemeLibrary.usecase.displayName == "Use Case")
            #expect(ThemeLibrary.terminal.displayName == "Terminal")
        }
    }
}
