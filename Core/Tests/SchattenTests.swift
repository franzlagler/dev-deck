import Foundation
import Testing
@testable import DevDeckCore

/// Hard shadow below boxes (ADR 0074): an offset in the border color, off by default.
@Suite("Schattenversatz")
struct ShadowTests {
    @Test func tokenInTheGroupBoxes() throws {
        let t = try #require(TokenSchema.token("shadow-offset"))
        #expect(t.group == .boxes)
        #expect(t.defaultValue == "0px")
        #expect(t.inheritsOf == nil)
        #expect(t.range == 0...16 && t.step == 1)
        #expect(t.inPixels)
        #expect(t.editorTitle == "Schattenversatz")
        #expect(Theme.standard.value("shadow-offset") == "0px")
    }

    @Test func onlyPixelValuesInRange() throws {
        let t = try #require(TokenSchema.token("shadow-offset"))
        #expect(t.check("12px") == nil)
        #expect(t.check("0px") == nil)
        #expect(t.check("17px") != nil)
        #expect(t.check("-2px") != nil)
        #expect(t.check("red") != nil)
    }

    @Test func boxesCastTheShadow() {
        let style = SlidesScaffold.slidesStyle
        let shadow = "box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-box-border);"
        // Flow, group, hierarchy, box, cycle, pyramid, matrix (header and data cells): one shadow per rule.
        #expect(style.contains("border-radius: var(--radius); padding: var(--space-box-y) var(--space-box-x); \(shadow)"))
        #expect(style.contains("border-radius: var(--radius); padding: var(--space-box-y) var(--space-box-x); align-content: center; text-align: center; \(shadow)"))
        #expect(style.contains("border-radius: var(--radius); padding: var(--space-box-y) var(--space-box-x); text-align: center; \(shadow)"))
        #expect(style.components(separatedBy: shadow).count == 5)
        // Empty matrix cells are not boxes.
        #expect(style.contains(".matrix td:empty { background: none; border: 0; box-shadow: none; }"))
        // Code blocks cast it in the color of their border.
        #expect(style.contains("overflow-wrap: anywhere; box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-code-border); }"))
    }

    @Test func arrowsSitBehindTheShadow() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains(":is(.flow-horizontal, .cycle) > li + li::before { left: calc(-1 * var(--space-gap) - var(--border-width) + var(--abstand) + var(--shadow-offset)); width: calc(var(--space-gap) - 2 * var(--abstand) - var(--shadow-offset)); }"))
        #expect(style.contains("top: calc(-1 * var(--space-gap) - var(--border-width) + var(--abstand) + var(--shadow-offset)); height: calc(var(--space-gap) - 2 * var(--abstand) - var(--shadow-offset));"))
    }

    @Test func calloutsWithFrameCastTheShadowInTheirColor() {
        let css = Design.css(for: Theme(name: "T", values: ["callout-style": "border"]))
        for v in ["info", "success", "warning", "error"] {
            #expect(css.contains(".callout-\(v) { box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-\(v)); border: var(--border-width) solid var(--color-\(v)); }"), "\(v)")
        }
    }

    @Test func shadowFitsInTheGap() {
        // A shadow wider than the gap between the boxes covers the arrows.
        for theme in ThemeLibrary.fixedOriginals {
            let offset = Double(theme.value("shadow-offset").dropLast(2)) ?? 0
            let gap = Double(theme.value("space-gap").dropLast(2)) ?? 0
            #expect(offset * 2 <= gap, "\(theme.name)")
        }
    }

    @Test func english() {
        Localization.$overwritten.withValue("en") {
            #expect(TokenSchema.token("shadow-offset")?.editorTitle == "Shadow offset")
        }
    }
}
