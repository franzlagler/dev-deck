import Foundation
import Testing
@testable import DevDeckCore

/// Area „Diagramme“ in the Theme: shape of the guide lines, ends by radius (ADR 0043).
@Suite("Chart styling")
struct ChartsDesignTests {
    private func css(_ design: [String: String] = [:], radius: String = "12px") -> String {
        var theme = Theme(name: "T", design: design)
        theme.values["radius"] = radius
        return Design.css(for: theme)
    }

    @Test func zeroLineFollowsTheRadius() {
        #expect(css().contains(".chart .nulllinie { stroke-linecap: round; }"))
        #expect(css(radius: "0px").contains(".chart .nulllinie { stroke-linecap: butt; }"))
    }

    @Test func optionInSchema() {
        let option = DesignSchema.option("chart-grid")
        #expect(option?.range == "Diagramme")
        #expect(option?.label == "Hilfslinien")
        #expect(option?.selection.map(\.value) == ["none", "dots", "dashes", "solid"])
        #expect(option?.defaultValue == "dots")
        #expect(DesignSchema.ranges.last == "Diagramme")
    }

    @Test func pointsAreRoundAtRadius() {
        #expect(css().contains(".chart .gitter { stroke-dasharray: 0 calc(min(var(--line-width), 2px) * 4); stroke-linecap: round; }"))
    }

    @Test func pointsAreAngularWithoutRadius() {
        #expect(css(radius: "0px").contains(".chart .gitter { stroke-dasharray: min(var(--line-width), 2px) calc(min(var(--line-width), 2px) * 3); stroke-linecap: butt; }"))
    }

    @Test func strokes() {
        #expect(css(["chart-grid": "dashes"]).contains(".chart .gitter { stroke-dasharray: calc(min(var(--line-width), 2px) * 3) calc(min(var(--line-width), 2px) * 4); stroke-linecap: round; }"))
        #expect(css(["chart-grid": "dashes"], radius: "0px").contains("stroke-linecap: butt; }"))
    }

    @Test func solidAndNo() {
        #expect(css(["chart-grid": "solid"]).contains(".chart .gitter { stroke-dasharray: none; }"))
        #expect(css(["chart-grid": "none"]).contains(".chart .gitter { display: none; }"))
    }

    @Test func sampleSlideShowsAChart() {
        let slide = DesignSchema.sampleSlide(for: "Diagramme")
        #expect(slide.html.contains("chart-bar"))
        #expect(Rules.standard.check(slide).isEmpty)
        #expect(SlidesScaffold.content(for: slide, step: nil, language: "de").contains("<svg"))
    }

    @Test func englishNames() {
        Localization.$overwritten.withValue("en") {
            #expect(DesignSchema.rangeName("Diagramme") == "Charts")
            #expect(DesignSchema.option("chart-grid")?.title == "Grid lines")
            #expect(DesignSchema.option("chart-grid")?.selection.map(\.title) == ["None", "Dots", "Dashes", "Solid"])
        }
    }

    @Test func standardThemeHasNoNewContrastFindings() {
        #expect(Rules.standard.check(Deck(language: "de", slides: [])).isEmpty)
    }
}
