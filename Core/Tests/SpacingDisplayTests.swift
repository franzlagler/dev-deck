import Foundation
import Testing
@testable import DevDeckCore

/// The spacing values in the Theme editor become visible: three diagrams in the style of the class reference (ADR 0051) with the dimensions from the Theme.
@Suite("Display of spacing")
struct SpacingDisplayTests {
    private let t = Theme(name: "T", values: ["space-slide": "96px", "space-block": "54px", "space-gap": "48px"])
    private var schemes: [SpacingSchema] { TokenGroup.spacing.spacingSchemes(for: t) }

    @Test func threeSchemesForMarginRhythmAndColumns() {
        #expect(schemes.map(\.title) == ["Slide margin 96 px", "Block spacing 54 px", "Column spacing 48 px"])
        #expect(TokenGroup.colors.spacingSchemes(for: t).isEmpty)
        #expect(TokenGroup.spacing.masterSlides(for: t).isEmpty)
    }

    @Test func allAreasLieInTheSlide() {
        for schema in schemes {
            for f in schema.schema.areas {
                #expect(f.x >= 0 && f.y >= 0 && f.x + f.width <= 1.0001 && f.y + f.height <= 1.0001, "\(schema.title): \(f)")
            }
            for m in schema.dimensions { #expect((0...1).contains(m.x) && (0...1).contains(m.y), "\(schema.title): \(m.text)") }
        }
    }

    /// The dimension line has the true proportion to the slide: 96 of 1920 px width, 54 of 1080 px height, 48 of 1920 px.
    @Test func theDimensionLineHasTheRealRatio() throws {
        let margin = try #require(schemes[0].schema.areas.first { $0.kind == .strich && $0.height == 0 })
        // The line starts a little before the edge and ends just before the content area.
        #expect(abs(margin.width - (96.0 / 1920 - 0.008 - 0.008)) < 0.0001)
        let block = try #require(schemes[1].schema.areas.first { $0.kind == .strich && $0.width == 0 })
        #expect(abs(block.height - 54.0 / 1080) < 0.0001)
        let column = try #require(schemes[2].schema.areas.first { $0.kind == .strich && $0.height == 0 })
        #expect(abs(column.width - 48.0 / 1920) < 0.0001)
    }

    @Test func theDimensionsFollowTheTheme() {
        let different = Theme(name: "T", values: ["space-slide": "48px", "space-block": "24px", "space-gap": "32px"])
        let numbers = TokenGroup.spacing.spacingSchemes(for: different).flatMap(\.dimensions).map(\.text)
        #expect(Set(numbers) == ["48", "24", "32"])
    }

    @Test func aVeryNarrowMarginGetsAHint() {
        #expect(Theme(name: "T", values: ["space-slide": "24px"]).slideMarginToNarrow)
        #expect(!Theme(name: "T", values: ["space-slide": "32px"]).slideMarginToNarrow)
        #expect(!Theme.standard.slideMarginToNarrow)
        #expect(Theme.minimumMargin == 32)
    }
}
