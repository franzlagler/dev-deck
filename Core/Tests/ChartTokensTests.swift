import Foundation
import Testing
@testable import DevDeckCore

/// Dedicated Tokens for charts and a dedicated group in the Theme editor (ADR 0045).
@Suite("Chart Tokens")
struct ChartTokensTests {
    private let names = ["color-chart-grid", "color-chart-border", "color-chart-1", "color-chart-2", "color-chart-3",
                         "color-chart-4", "color-chart-5", "color-chart-6"]

    @Test func ownGroupWithEightTokens() {
        // After that follow the two table Tokens (own section in the Theme editor).
        #expect(TokenGroup.charts.tokens.map(\.name) == names + ["table-lines-weight"])
        for name in names { #expect(TokenSchema.token(name)?.group == .charts, "\(name)") }
        // The group sits between boxes and code.
        let order = TokenGroup.allCases
        #expect(order.firstIndex(of: .charts) == order.firstIndex(of: .boxes)! + 1)
    }

    @Test func defaultsFollowThePreviousAppearance() {
        // Without their own value, existing Themes look the same as before.
        let inherits = ["color-chart-grid": "color-box-border", "color-chart-border": "color-box-border", "color-chart-1": "color-accent",
                    "color-chart-2": "color-text", "color-chart-3": "color-info", "color-chart-4": "color-success",
                    "color-chart-5": "color-warning", "color-chart-6": "color-error"]
        for (name, of) in inherits { #expect(TokenSchema.token(name)?.inheritsOf == of, "\(name)") }
        let theme = Theme(name: "T", values: ["color-box-border": "#123456", "color-accent": "#abcdef"])
        #expect(theme.value("color-chart-grid") == "#123456")
        #expect(theme.value("color-chart-1") == "#abcdef")
        #expect(Theme(name: "T", values: ["color-chart-1": "#000000"]).value("color-chart-1") == "#000000")
    }

    @Test func titleAreUniqueAndTranslated() {
        let short = TokenGroup.charts.tokens.map(\.editorTitle).dropLast(1).map { $0 }
        #expect(Set(short).count == short.count)
        #expect(short == ["Grid lines", "Border and axis", "Series 1", "Series 2", "Series 3", "Series 4", "Series 5", "Series 6"])
        Localization.$overwritten.withValue("en") {
            #expect(TokenGroup.charts.name == "Charts and tables")
            #expect(TokenGroup.charts.tokens.map(\.editorTitle).dropLast(1) == ["Grid lines", "Border and axis", "Series 1", "Series 2", "Series 3", "Series 4", "Series 5", "Series 6"])
        }
    }

    @Test func chartsUseTheTokens() {
        let html = Charts.prepare("""
        <table class="chart-bar"><caption>A</caption>
        <tr><td></td><th scope="col">x</th><th scope="col">y</th></tr>
        <tr><th scope="row">a</th><td>1</td><td>2</td></tr></table>
        """)
        #expect(html.contains("var(--color-chart-1)") && html.contains("var(--color-chart-2)"))
        #expect(!html.contains("var(--color-accent)") && !html.contains("var(--color-info)"))
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains(".chart .grid { stroke: var(--color-chart-grid);"))
        #expect(style.contains(".chart .zero-line { stroke: var(--color-chart-border);"))
        #expect(style.contains(".chart :is(.bar, .segment, .legend) { stroke: var(--color-chart-border);"))
    }

    @Test func contrastTheRowsAndOfTheBorder() {
        // Without custom series colors there are no additional pairs: accent, text, info … are already covered.
        #expect(!Theme(name: "T").contrastPairs.contains { $0.foreground.hasPrefix("color-chart") || $0.background.hasPrefix("color-chart") })
        // Custom series color: 3 : 1 against the background, and the text on it 4.5 : 1.
        let own = Theme(name: "T", values: ["color-chart-2": "#336699"]).contrastPairs
        #expect(own.contains { $0.foreground == "color-chart-2" && $0.background == "color-background" && $0.minimum == 3 })
        #expect(own.contains { $0.foreground == "color-background" && $0.background == "color-chart-2" && $0.minimum == 4.5 })
        // A series color that is too light is reported.
        let theme = Theme(name: "T", values: ["color-chart-3": "#f0f0f0"])
        #expect(theme.contrastPairs.contains { $0.foreground == "color-chart-3" })
        let findings = Rules.standard.check(Deck(language: "de", slides: [], theme: theme)).filter { $0.rule == .contrast }
        #expect(!findings.isEmpty)
    }

    @Test func masterSlidesShowBarAndDonut() {
        let slides = TokenGroup.charts.masterSlides
        #expect(slides.map(\.id) == ["charts-bar", "charts-donut", "charts-table"])
        #expect(slides[2].html.contains("<table>") && slides[2].html.contains(#"<th scope="col">"#))
        #expect(slides[0].html.contains(#"class="chart-bar""#))
        #expect(slides[1].html.contains(#"class="chart-donut push-center""#))
        // The donut sits centered including its label; the label then sits above the ring.
        #expect(slides[1].html.contains(#"<caption class="push-center">"#))
        // The donut shows all six series colors.
        #expect(Charts.prepare(slides[1].html).components(separatedBy: #"class="segment""#).count == 7)
    }
}
