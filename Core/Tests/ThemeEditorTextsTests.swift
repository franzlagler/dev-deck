import Foundation
import Testing
@testable import DevDeckCore

/// Texts of the values in the Theme editor: the title says what it is; the description only where it takes effect or what to
/// watch out for – without group names and without repeating the title.
@Suite("Texte im Theme-Editor")
struct ThemeEditorTextsTests {
    @Test func descriptionRepeatsNeitherTitleYetGroup() {
        for token in TokenSchema.tokens {
            let description = token.descriptionText.lowercased()
            #expect(!description.hasPrefix(token.editorTitle.lowercased()), "\(token.name)")
            #expect(!description.hasPrefix(token.titleText.lowercased()), "\(token.name)")
            for outdated in ["callout ", "code:", "kacheln"] { #expect(!description.contains(outdated), "\(token.name)") }
        }
    }

    @Test func shortTitleInContextTheGroup() {
        // Within the group „Text“ suffices; messages outside it (contrast) still use the unambiguous title.
        #expect(TokenSchema.token("font-body")?.editorTitle == "Text")
        #expect(TokenSchema.token("font-code")?.editorTitle == "Code")
        #expect(TokenSchema.token("color-code-background")?.editorTitle == "Background")
        #expect(TokenSchema.token("color-code-background")?.titleText == "Code background")
        #expect(TokenSchema.token("color-box-border")?.editorTitle == "Border")
        #expect(TokenSchema.token("color-info-surface")?.editorTitle == "Info · Surface")
        // „Links“ in German is also the direction (English „Left“) – hence „Hyperlinks“.
        #expect(TokenSchema.token("color-link")?.titleText == "Hyperlinks")
        for group in TokenGroup.allCases {
            let title = group.tokens.map(\.editorTitle)
            #expect(Set(title).count == title.count, "\(group)")
        }
    }

    @Test func emptyDescriptionWhenNothingToAddIs() {
        for name in ["color-background", "color-link", "color-on-accent", "font-body", "font-weight-heading", "color-code-text", "syntax-function"] {
            #expect(TokenSchema.token(name)?.description == "", "\(name)")
        }
        #expect(TokenSchema.token("space-gap")?.description == "Between columns and the boxes of flows and groups")
    }

    @Test func calloutsHaveAOwnSection() throws {
        let sections = TokenGroup.boxes.sections
        #expect(sections.map(\.title) == [nil, "Callouts"])
        let callouts = sections[1]
        #expect(callouts.title == "Callouts")
        #expect(callouts.tokens.map(\.name) == ["callout-style", "color-info", "color-info-surface", "color-success", "color-success-surface",
                                                "color-warning", "color-warning-surface", "color-error", "color-error-surface"])
        #expect(callouts.footnote == "Color: stripe or border and icon. Surface: tinted background.")
        for token in callouts.tokens where token.kind == .color { #expect(token.description == "", "\(token.name)") }
        // The tables sit with the charts, in a section of their own below the chart tokens.
        let charts = TokenGroup.charts.sections
        #expect(charts.map(\.title) == [nil, "Tables"])
        #expect(charts[1].tokens.map(\.name) == ["table-lines-weight"])
        #expect(charts.flatMap(\.tokens) == TokenGroup.charts.tokens)
        // All other groups: one section with all tokens; the font has three (Schriften, Überschriften, Text), which together contain all of them.
        for group in TokenGroup.allCases where group != .boxes && group != .font && group != .charts {
            #expect(group.sections.map(\.tokens) == [group.tokens], "\(group)")
        }
        #expect(TokenGroup.font.sections.flatMap(\.tokens) == TokenGroup.font.tokens)
        #expect(sections.flatMap(\.tokens) == TokenGroup.boxes.tokens)
    }

    @Test func english() {
        Localization.$overwritten.withValue("en") {
            #expect(TokenSchema.token("font-body")?.editorTitle == "Text")
            #expect(TokenSchema.token("color-link")?.titleText == "Hyperlinks")
            #expect(TokenSchema.token("color-info-surface")?.editorTitle == "Info · Surface")
            #expect(TokenGroup.boxes.sections[1].footnote == "Color: stripe or border and icon. Surface: tinted background.")
        }
    }
}

/// Numeric values with stepper: range and step per token; validation, typing and stepper follow the same limits.
@Suite("ValueRanges")
struct ValueRangesTests {
    @Test(arguments: [
        ("size-base", 24.0, 72.0, 1.0), ("space-slide", 0, 240, 4), ("space-block", 0, 120, 4), ("space-gap", 0, 160, 4),
        ("space-box-y", 0, 80, 2), ("space-box-x", 0, 120, 2),
        ("radius", 0, 64, 2), ("radius-small", 0, 32, 1), ("border-width", 0, 10, 1), ("line-width", 1, 10, 1),
        ("line-height-text", 1.2, 2.0, 0.05), ("line-height-heading", 0.9, 1.6, 0.05),
        ("letter-spacing-heading", -0.1, 0.2, 0.01), ("size-code", 0.6, 1.0, 0.05),
    ])
    func rangeAndStep(_ name: String, _ min: Double, _ max: Double, _ step: Double) throws {
        let token = try #require(TokenSchema.token(name))
        #expect(token.range == min...max, "\(name)")
        #expect(token.step == step, "\(name)")
        #expect(token.withStepper)
        #expect(token.check(token.formatted(max)) == nil, "\(name)")
        #expect(token.check(token.formatted(max + step)) != nil, "\(name)")
        #expect(token.check(token.defaultValue) == nil, "\(name)")
    }

    @Test func withoutStepper() {
        for name in ["color-text", "font-body", "font-weight-heading", "size-scale"] {
            #expect(TokenSchema.token(name)?.withStepper == false, "\(name)")
        }
    }

    @Test func formatWithUnitWithoutRoundingError() throws {
        #expect(TokenSchema.token("radius")!.formatted(14) == "14px")
        #expect(TokenSchema.token("line-height-text")!.formatted(1.4 + 0.05) == "1.45")
        #expect(TokenSchema.token("letter-spacing-heading")!.formatted(-0.01 - 0.01) == "-0.02em")
        #expect(TokenSchema.token("size-code")!.formatted(0.8) == "0.8")
        #expect(TokenSchema.token("radius")!.number(from: "12px") == 12)
        #expect(TokenSchema.token("letter-spacing-heading")!.number(from: "-0.02em") == -0.02)
        #expect(TokenSchema.token("letter-spacing-heading")!.number(from: "0") == 0)
        #expect(TokenSchema.token("line-height-text")!.number(from: "1.4") == 1.4)
    }

    @Test func inputWithUnit() {
        #expect(TokenSchema.token("letter-spacing-heading")!.value(fromInput: "-0,02") == "-0.02em")
        #expect(TokenSchema.token("line-height-text")!.value(fromInput: "1,5") == "1.5")
        // Minus only where the range allows negative values.
        #expect(TokenSchema.token("radius")!.value(fromInput: "-4") == "4px")
        #expect(TokenSchema.token("radius")!.value(fromInput: "") == "")
    }

    @Test func maximumWithMessage() {
        Localization.$overwritten.withValue("de") {
            #expect(TokenSchema.token("space-slide")!.check("300px") == "Höchstens 240px.")
        }
        Localization.$overwritten.withValue("en") {
            #expect(TokenSchema.token("space-slide")!.check("300px") == "At most 240px.")
        }
    }
}

@Suite("Innenabstand der Kästen")
struct BoxGapTests {
    @Test func twoTokensInTabBoxes() {
        for name in ["space-box-y", "space-box-x"] {
            #expect(TokenSchema.token(name)?.group == .boxes)
        }
        #expect(TokenSchema.token("space-box-y")?.defaultValue == "16px")
        #expect(TokenSchema.token("space-box-x")?.defaultValue == "32px")
    }

    @Test func boxesUseThePadding() {
        let css = SlidesScaffold.slidesStyle
        #expect(css.contains("padding: var(--space-box-y) var(--space-box-x);"))
        #expect(!css.contains("padding: calc(var(--space-block) / 2) var(--space-block); align-content"))
    }
}
