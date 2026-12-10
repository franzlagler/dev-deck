import Foundation
import Testing
@testable import DevDeckCore

/// The sizes in the Theme editor show what they do: all steps at true size, from top to bottom, with their use –
/// on one slide if it fits, otherwise on two. Plus the code size.
@Suite("Display of sizes")
struct SizesDisplayTests {
    private func theme(basis: String = "40px", ratio: String = "1.25", code: String = "0.8") -> Theme {
        Theme(name: "T", values: ["size-base": basis, "size-scale": ratio, "size-code": code])
    }
    private func slides(_ t: Theme) -> [Slide] { TokenGroup.sizes.masterSlides(for: t) }

    @Test func balancedFitsOnASlide() throws {
        let f = slides(theme())
        #expect(f.count == 1 && f[0].id == "sizes")
        for step in SizeStep.allCases { #expect(f[0].html.contains(step.className), "\(step)") }
        #expect(Rules.standard.check(f[0]).isEmpty)
    }

    @Test func subtleAndClearlyFitAlsoOnASlide() {
        #expect(slides(theme(ratio: "1.2")).count == 1)
        #expect(slides(theme(ratio: "1.333")).count == 1)
    }

    @Test func strongFitsNotAndSplitsItselfOnTwoSlides() {
        let f = slides(theme(ratio: "1.5"))
        #expect(f.map(\.id) == ["sizes-upper", "sizes-lowercase"])
        #expect(f[0].html.contains("size-4xl") && f[0].html.contains("size-3xl") && !f[0].html.contains("size-md"))
        for step in [SizeStep.xxl, .xl, .lg, .md, .sm] { #expect(f[1].html.contains(step.className), "\(step)") }
        #expect(!f[1].html.contains("size-4xl"))
        for slide in f { #expect(Rules.standard.check(slide).isEmpty, "\(slide.id)") }
    }

    @Test func theNeedAlignsItselfByTheTheme() {
        let lowercase = TokenGroup.sizes.requiredHeight(theme(ratio: "1.25"))
        let upper = TokenGroup.sizes.requiredHeight(theme(ratio: "1.5"))
        let free = Double(SlidesScaffold.height - 2 * 96)
        #expect(lowercase < free && upper > free)
    }

    @Test func aLargerBaseSizeSplitsAlso() {
        #expect(slides(theme(basis: "56px")).count == 2)
    }

    @Test func longStepsGetShorterTextsWhenTheWidthNotSuffices() throws {
        let balanced = try #require(slides(theme()).first).html
        let strong = try #require(slides(theme(ratio: "1.5")).first).html
        // At 1.25 it says „42 % weniger“, at 1.5 only the number alone fits.
        #expect(balanced.contains("42 % weniger"))
        #expect(!strong.contains("fewer") && strong.contains("42 %"))
    }

    @Test func eachLineHasTheUsageLinks() throws {
        let html = try #require(slides(theme()).first).html
        for role in ["Große Zahl", "Titelfolie", "Folientitel", "Überschrift", "Untertitel", "Text", "Quelle"] {
            #expect(html.contains(role), "\(role)")
        }
        // On the left the step sits above the use, right-aligned and centered on the row.
        for step in SizeStep.allCases { #expect(html.contains(">\(step.rawValue)</strong><br>"), "\(step)") }
        #expect(html.contains("align-items: center") && html.contains("text-align: right"))
        // A single line separates the left column from the text, over the whole height – no border per row that would break off.
        #expect(html.components(separatedBy: "linear-gradient(var(--color-box-border)").count == 2)
        #expect(!html.contains("border-right"))
        #expect(!html.contains("margin-bottom"))
    }

    @Test func codeSizeWithLowerBound() {
        #expect(theme().codeSize.px == 32 && !theme().codeSize.atMinimum)
        // With a small base size the lower limit of 24 px applies.
        let lowercase = theme(basis: "30px", code: "0.6").codeSize
        #expect(lowercase.px == 24 && lowercase.atMinimum)
    }
}
