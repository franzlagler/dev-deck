import Foundation
import Testing
@testable import DevDeckCore

/// Bar and donut charts: the source is a table, the scaffold draws the SVG (ADR 0042).
@Suite("Charts")
struct ChartsTests {
    private let bar = """
    <table class="chart-bar">
      <caption>Umsatz je Quartal</caption>
      <tr><td></td><th scope="col">2025</th></tr>
      <tr><th scope="row">Q1</th><td>30</td></tr>
      <tr><th scope="row">Q2</th><td>50</td></tr>
      <tr><th scope="row">Q3</th><td>38</td></tr>
      <tr><th scope="row">Q4</th><td>62</td></tr>
    </table>
    """
    private let twoRows = """
    <table class="chart-bar">
      <caption>Nutzer</caption>
      <tr><td></td><th scope="col">Web</th><th scope="col">App</th></tr>
      <tr><th scope="row">Jan</th><td>10</td><td>5</td></tr>
      <tr><th scope="row">Feb</th><td>20</td><td>15</td></tr>
      <tr><th scope="row">Mär</th><td>30</td><td>25</td></tr>
    </table>
    """
    private let donut = """
    <table class="chart-donut">
      <caption>Anteile</caption>
      <tr><td></td><th scope="col">Anteil</th></tr>
      <tr><th scope="row">Alpha</th><td>50</td></tr>
      <tr><th scope="row">Beta</th><td>25</td></tr>
      <tr><th scope="row">Gamma</th><td>25</td></tr>
    </table>
    """

    private func count(_ part: String, in text: String) -> Int { text.components(separatedBy: part).count - 1 }

    // MARK: Numbers and scale

    @Test func numbersByLanguage() {
        #expect(Charts.number("1.234,5", language: "de") == 1234.5)
        #expect(Charts.number("1,5", language: "de") == 1.5)
        #expect(Charts.number("1,234.5", language: "en") == 1234.5)
        #expect(Charts.number("12 %", language: "de") == 12)
        #expect(Charts.number(" 30 ", language: "de") == 30)
        #expect(Charts.number("-3", language: "de") == -3)
        #expect(Charts.number("abc", language: "de") == nil)
        #expect(Charts.number("", language: "de") == nil)
    }

    @Test func scaleWithRoundSteps() {
        #expect(Charts.scale(minimum: 0, maximum: 62).marks == [0, 20, 40, 60, 80])
        #expect(Charts.scale(minimum: 0, maximum: 100).marks == [0, 20, 40, 60, 80, 100])
        #expect(Charts.scale(minimum: 0, maximum: 7).marks == [0, 2, 4, 6, 8])
        #expect(Charts.scale(minimum: -5, maximum: 12).marks.first! <= -5)
        #expect(Charts.scale(minimum: 0, maximum: 0).marks.count >= 2)
    }

    // MARK: Data

    @Test func tableIsRead() throws {
        let data = try #require(Charts.data(from: HTMLFragment(twoRows).root.children("table")[0], language: "de"))
        #expect(data.title == "User")
        #expect(data.categories == ["Jan", "Feb", "Mär"])
        #expect(data.rows.map(\.name) == ["Web", "App"])
        #expect(data.rows[1].values == [5, 15, 25])
    }

    @Test func noNumberExistsNoData() {
        let broken = #"<table class="chart-bar"><tr><td></td><th scope="col">A</th></tr><tr><th scope="row">x</th><td>viel</td></tr></table>"#
        #expect(Charts.data(from: HTMLFragment(broken).root.children("table")[0], language: "de") == nil)
    }

    // MARK: Presentation

    @Test func barAreDrawnAndTableHidden() {
        let html = Charts.prepare(bar)
        #expect(html.contains("<svg"))
        #expect(html.contains(#"aria-hidden="true""#))
        #expect(count(#"class="bar""#, in: html) == 4)
        #expect(html.contains("visually-hidden"))
        #expect(html.contains("<caption>Umsatz je Quartal</caption>"))
        for value in ["30", "50", "38", "62"] { #expect(html.contains(">\(value)</text>"), "\(value)") }
    }

    @Test func onlyColorsFromTheTheme() {
        for source in [bar, twoRows, donut] {
            let html = Charts.prepare(source)
            let svg = String(html[html.range(of: "<svg")!.lowerBound..<html.range(of: "</svg>", options: .backwards)!.upperBound])
            #expect(!svg.contains("#"), "feste Farbe")
            #expect(!svg.contains("rgb"), "feste Farbe")
            #expect(svg.contains("var(--color-"))
        }
    }

    @Test func horizontalAndStackedAreOwnClasses() {
        let horizontal = Charts.prepare(bar.replacingOccurrences(of: "chart-bar", with: "chart-bar-horizontal"))
        #expect(count(#"class="bar""#, in: horizontal) == 4)
        let stacked = Charts.prepare(twoRows.replacingOccurrences(of: "chart-bar", with: "chart-bar-stacked"))
        #expect(count(#"class="bar""#, in: stacked) == 6)
    }

    @Test func lineChartExistsEsForNowNot() {
        // ADR 0044: A table with chart-line remains an ordinary table.
        let table = bar.replacingOccurrences(of: "chart-bar", with: "chart-line")
        #expect(Charts.prepare(table) == table)
        #expect(!Classes.catalog.map(\.name).contains("chart-line"))
        #expect(!AgentContext.systemPrompt.contains("chart-line"))
        #expect(!SlidesElement.allCases.map(\.name).contains("LineChart"))
    }

    @Test func barHaveRoundedEnds() {
        // The radius comes from the Theme; smaller than half the bar width.
        let round = Charts.prepare(bar, radius: 12)
        let angular = Charts.prepare(bar, radius: 0)
        #expect(round.contains(" A 12.0 12.0 "))
        #expect(!angular.contains(" A "))
        #expect(round.contains("<path class=\"bar\""))
    }

    @Test func donutSegmentsFollowTheRadius() {
        let round = Charts.prepare(donut, radius: 12)
        let angular = Charts.prepare(donut, radius: 0)
        // Rounded corners are real arcs in the path; the border comes from the stylesheet, not from a stroke in the path.
        #expect(round.contains(" A 12.0 12.0 0 0 1 "))
        #expect(!angular.contains(" A 12.0 12.0 "))
        #expect(!round.contains("stroke"))
        #expect(round.components(separatedBy: "class=\"segment\"").count == 4)
    }

    @Test func zeroLineLiesOverTheBar() {
        // At 0 only the thicker zero line is drawn, and it is drawn after the bars.
        for kind in [bar, bar.replacingOccurrences(of: "chart-bar", with: "chart-bar-horizontal")] {
            let html = Charts.prepare(kind)
            #expect(count("class=\"nulllinie\"", in: html) == 1)
            let line = html.range(of: "class=\"nulllinie\"")!.lowerBound
            let lastBar = html.range(of: "class=\"bar\"", options: .backwards)!.lowerBound
            #expect(line > lastBar)
        }
    }

    @Test func chartsHaveNoShadow() {
        for html in [bar, bar.replacingOccurrences(of: "chart-bar", with: "chart-bar-horizontal"), donut, bar.replacingOccurrences(of: "chart-bar", with: "chart-bar-stacked")] {
            #expect(!Charts.prepare(html).contains("shadow"))
        }
        #expect(!SlidesScaffold.slidesStyle.contains(".schatten"))
    }

    @Test func labelIsMovable() {
        func title(_ html: String) -> String {
            let h = Charts.prepare(html)
            return String(h[h.range(of: #"class="titel""#)!.lowerBound...].prefix(100))
        }
        func with(_ className: String, in html: String) -> String { html.replacingOccurrences(of: "<caption>", with: #"<caption class="\#(className)">"#) }
        // The position depends on the width of the drawing: bars fill the slide, the donut is narrower.
        func width(_ source: String) -> Double {
            let rest = Charts.prepare(source).components(separatedBy: #"viewBox="0 0 "#)[1]
            return Double(rest.prefix { $0.isNumber })!
        }
        // For the donut, „mittig“ sits on the center of the ring, not of the drawing (see donutBeschriftungSitztMittigUeberDemRing).
        for source in [bar, bar.replacingOccurrences(of: "chart-bar", with: "chart-bar-horizontal")] {
            let b = width(source)
            #expect(title(source).contains(#"x="0""#), "links ist der Standard")
            #expect(title(with("push-left", in: source)).contains(#"x="0""#))
            let center = title(with("push-center", in: source))
            #expect(center.contains(#"x="\#(b / 2)""#) && center.contains(#"text-anchor="middle""#))
            let right = title(with("push-right", in: source))
            #expect(right.contains(#"x="\#(b)""#) && right.contains(#"text-anchor="end""#))
        }
    }

    /// With `push-center` the donut's label sits centered over the ring, not centered over the drawing: the labels of the
    /// segments on the left and right differ in width, so the center of the drawing lies next to the center of the ring.
    @Test func donutLabelSitsCenteredOverTheRing() throws {
        func number(_ html: String, by mark: String) -> Double? {
            guard let r = html.range(of: mark) else { return nil }
            return Double(html[r.upperBound...].prefix { $0.isNumber || $0 == "." })
        }
        func source(_ title: String) -> String {
            // Alpha sits to the right of the ring, the long name on the left: the drawing is different in width on the left and right.
            """
            <table class="chart-donut">
              <caption class="push-center">\(title)</caption>
              <tr><td></td><th scope="col">Anteil</th></tr>
              <tr><th scope="row">Alpha</th><td>50</td></tr>
              <tr><th scope="row">Ein sehr langer Name links</th><td>25</td></tr>
              <tr><th scope="row">Gamma</th><td>25</td></tr>
              <tfoot><tr><th scope="row">Gesamt</th><td>100</td></tr></tfoot>
            </table>
            """
        }
        let html = Charts.prepare(source("Anteile"))
        let ringCenter = try #require(number(html, by: #"class="summe" x=""#))
        let titleX = try #require(number(html, by: #"class="titel" x=""#))
        let width = try #require(number(html, by: #"viewBox="0 0 "#))
        let titleWidth = Charts.textWidth("Anteile", bold: true)
        #expect(abs(titleX - ringCenter) < 0.2, "mittig über dem Ring")
        #expect(titleX - titleWidth / 2 >= 0 && titleX + titleWidth / 2 <= width, "bleibt in der Zeichnung")
        #expect(html.contains(#"text-anchor="middle""#))

        // A label that is wider than the space left of the ring shifts to the right instead of being truncated.
        let long = "Anteile der Segmente am Gesamtvolumen im letzten Jahr"
        let wide = Charts.prepare(source(long))
        let wideX = try #require(number(wide, by: #"class="titel" x=""#))
        let wideWidth = try #require(number(wide, by: #"viewBox="0 0 "#))
        let w = Charts.textWidth(long, bold: true)
        #expect(wideX - w / 2 >= -0.5 && wideX + w / 2 <= wideWidth + 0.5)
    }

    @Test func labelAtEndStandsBelowTheChart() {
        let bottom = bar.replacingOccurrences(of: "<caption>Umsatz je Quartal</caption>\n", with: "")
            .replacingOccurrences(of: "</table>", with: "  <caption>Umsatz je Quartal</caption>\n</table>")
        let html = Charts.prepare(bottom)
        #expect(html.contains("Umsatz je Quartal</text>"))
        // Below the chart: outside the drawing area (y above 620), space remains at the top for the values.
        let title = String(html[html.range(of: #"class="titel""#)!.lowerBound...].prefix(100))
        let y = Double(title.components(separatedBy: #"y=""#)[1].prefix { $0 != "\"" })!
        #expect(y > 620)
        #expect(html.contains(#"viewBox="0 0 1728 680""#))
        // At the top the label stays at y 40.
        let up = Charts.prepare(bar)
        #expect(up.contains(#"class="titel" x="0" y="40""#))
    }

    @Test func pushBottomAnTheLabelSetsItBelowTheChart() {
        let html = Charts.prepare(bar.replacingOccurrences(of: "<caption>", with: #"<caption class="push-bottom">"#))
        let title = String(html[html.range(of: #"class="titel""#)!.lowerBound...].prefix(100))
        #expect(Double(title.components(separatedBy: #"y=""#)[1].prefix { $0 != "\"" })! > 620)
        // Together with push-center: bottom and centered.
        let center = Charts.prepare(bar.replacingOccurrences(of: "<caption>", with: #"<caption class="push-bottom push-center">"#))
        #expect(center.contains(#"text-anchor="middle""#) && center.contains(#"viewBox="0 0 1728 680""#))
    }

    @Test func layoutClassesGoOnTheChartOver() {
        // push-bottom and push-right act on the visible chart, not on the hidden table.
        let html = Charts.prepare(bar.replacingOccurrences(of: #"class="chart-bar""#, with: #"class="chart-bar push-bottom push-right""#))
        #expect(html.hasPrefix(#"<div class="chart push-bottom push-right">"#))
        #expect(html.contains(#"<table class="chart-bar visually-hidden">"#))
        // Without further classes the previous structure remains.
        #expect(Charts.prepare(bar).hasPrefix(#"<div class="chart">"#))
        // The stylesheet does not override the top outer margin: otherwise margin-top: auto would have no effect.
        #expect(SlidesScaffold.slidesStyle.contains(".chart { margin-bottom: var(--space-block); }"))
        #expect(!SlidesScaffold.slidesStyle.contains(".chart { margin: 0 0 var(--space-block); }"))
    }

    @Test func titleAndContentSitFlush() {
        func numberAttribute(_ attribute: String, in text: String) -> Double {
            let rest = text[text.range(of: "\(attribute)=\"")!.upperBound...]
            return Double(rest.prefix { $0 != "\"" })!
        }
        // Vertical bars: with short numbers the axis label moves close to the title, not to 150.
        let barHtml = Charts.prepare(bar)
        let grid = String(barHtml[barHtml.range(of: #"class="gitter""#)!.lowerBound...])
        #expect(numberAttribute("x1", in: grid) < 120)
        #expect(numberAttribute("x1", in: grid) >= 60)
        // Horizontal: the category names determine the width.
        let horizontal = Charts.prepare(bar.replacingOccurrences(of: "chart-bar", with: "chart-bar-horizontal"))
        let zeroLine = String(horizontal[horizontal.range(of: #"class="nulllinie""#)!.lowerBound...])
        #expect(numberAttribute("x1", in: zeroLine) == 90)
        // For the donut too the label is on the left by default (movable, see below).
        let donutHtml = Charts.prepare(donut)
        let title = String(donutHtml[donutHtml.range(of: #"class="titel""#)!.lowerBound...].prefix(120))
        #expect(title.contains(#"x="0""#) && !title.contains("text-anchor"))
        // Bars: the title is on the left.
        #expect(barHtml.contains(#"class="titel" x="0""#))
    }

    @Test func barAndSegmentsHaveAStrongFrame() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains(".chart :is(.bar, .segment, .legende) { stroke: var(--color-chart-border); stroke-width: var(--border-width);"))
    }

    @Test func donutGapGrowsWithTheFrame() {
        func start(_ gap: Double) -> String {
            let html = Charts.prepare(donut, radius: 12, gap: gap)
            return String(html[html.range(of: "class=\"segment\" d=\"M ")!.upperBound...].prefix(20))
        }
        #expect(start(8) != start(30))
        var theme = Theme.standard
        theme.values["border-width"] = "8px"
        #expect(SlidesScaffold.donutGap(in: theme) == 16)
        theme.values["border-width"] = "0px"
        #expect(SlidesScaffold.donutGap(in: theme) == 8)
    }

    @Test func donutWithTinySegmentStaysDrawable() {
        let lowercase = donut.replacingOccurrences(of: "<td>25</td></tr>\n    </table>", with: "<td>0.01</td></tr>\n    </table>")
        #expect(Charts.prepare(lowercase, radius: 12).contains("class=\"segment\""))
    }

    @Test func zeroLineHasNoGuideLineBelow() {
        // At 0 only the thicker zero line is drawn, not additionally a guide line.
        let html = Charts.prepare(bar)
        #expect(count("class=\"nulllinie\"", in: html) == 1)
        #expect(!html.contains("class=\"gitter\" x1=\"") || !html.contains(">0</text>") || count("class=\"gitter\"", in: html) == count("class=\"achse\"", in: html) - 5)
    }

    private let donutWithSum = """
    <table class="chart-donut">
      <caption>Umsatz</caption>
      <tr><td></td><th scope="col">Anteil</th></tr>
      <tr><th scope="row">Nord</th><td>12</td></tr>
      <tr><th scope="row">Süd</th><td>8</td></tr>
      <tfoot><tr><th scope="row">Gesamt</th><td>20 Mio. €</td></tr></tfoot>
    </table>
    """

    /// The total is a value, not a style: it sits in the table's `<tfoot>` row (label and text freely chosen).
    @Test func donutShowsTheTotalValueFromTheFooter() {
        let html = Charts.prepare(donutWithSum)
        #expect(html.contains(#"class="summe""#) && html.contains(">20 Mio. €</text>"))
        #expect(html.contains(#"class="achse""#) && html.contains(">Gesamt</text>"))
        // The footer row is not a category: two segments, the sum of the shares remains 12 + 8.
        #expect(count(#"class="segment""#, in: html) == 2)
        #expect(html.contains("Nord 60 %") && html.contains("Süd 40 %"))
        // The table with the footer row is preserved for screen readers.
        #expect(html.contains("<tfoot>"))
    }

    @Test func donutWithoutFooterHasNothingInTheCenter() {
        let html = Charts.prepare(donut)
        #expect(!html.contains(#"class="summe""#) && !html.contains(">Gesamt</text>") && !html.contains(">Total</text>"))
    }

    @Test func footerAtBarIsNoCategory() {
        let with = bar.replacingOccurrences(of: "</table>", with: #"<tfoot><tr><th scope="row">Summe</th><td>180</td></tr></tfoot></table>"#)
        let html = Charts.prepare(with)
        #expect(count(#"class="bar""#, in: html) == count(#"class="bar""#, in: Charts.prepare(bar)))
        #expect(!html.contains(">Summe</text>"))
    }

    /// The donut is as wide as ring and labels, not as wide as the slide: it sits on the left under the label and
    /// can be moved with push-center or push-right.
    @Test func donutIsNarrowAndSitsLinks() throws {
        let html = Charts.prepare(donut)
        let rest = try #require(html.components(separatedBy: #"viewBox="0 0 "#).dropFirst().first)
        let width = try #require(Int(rest.prefix { $0.isNumber }))
        #expect(width < 1728 && width >= 600)
        #expect(html.contains("width: \(width)px; max-width: 100%"))
        #expect(html.contains(#"class="titel" x="0""#))
        let center = Charts.prepare(donut.replacingOccurrences(of: #"class="chart-donut""#, with: #"class="chart-donut push-center""#))
        #expect(center.contains(#"<div class="chart push-center">"#))
        // Bars still fill the width.
        #expect(!Charts.prepare(bar).contains("max-width: 100%\""))
    }

    @Test func scaleIsTheSlide() {
        let html = Charts.prepare(bar)
        #expect(html.contains("viewBox=\"0 0 1728 "))
    }

    @Test func multipleRowsAtBarHaveALegend() {
        let html = Charts.prepare(twoRows)
        #expect(html.contains(#"class="legende""#))
    }

    @Test func donutWithDirectLabel() {
        let html = Charts.prepare(donut)
        #expect(count(#"class="segment""#, in: html) == 3)
        #expect(html.contains("Alpha 50 %"))
        #expect(html.contains("Beta 25 %"))
    }

    @Test func englishNumberFormats() {
        let html = Charts.prepare(bar.replacingOccurrences(of: "<td>30</td>", with: "<td>1,234.5</td>"), language: "en")
        #expect(html.contains(">1,234.5</text>"))
        let de = Charts.prepare(bar.replacingOccurrences(of: "<td>30</td>", with: "<td>1.234,5</td>"), language: "de")
        #expect(de.contains(">1.234,5</text>"))
    }

    @Test func otherTablesRemainUnchanged() {
        let normal = "<table><tr><th>A</th></tr><tr><td>1</td></tr></table>"
        #expect(Charts.prepare(normal) == normal)
        let broken = #"<table class="chart-bar"><tr><td></td><th scope="col">A</th></tr><tr><th scope="row">x</th><td>viel</td></tr></table>"#
        #expect(Charts.prepare(broken) == broken)
    }

    @Test func inScaffoldAndInTheTextVersion() {
        let slide = Slide(id: "a", html: "<h2>Zahlen</h2>\n" + bar)
        #expect(SlidesScaffold.content(for: slide, step: nil, language: "de").contains("<svg"))
        let text = TextVersion.html(for: Deck(language: "de", slides: [slide]), withNotes: false)
        #expect(!text.contains("<svg"))
        #expect(text.contains("<td>62</td>"))
        #expect(!text.contains("visually-hidden"))
    }

    @Test func stylesheetKnowsTheCharts() {
        let style = SlidesScaffold.slidesStyle
        for pattern in [".chart", ".chart svg", ".chart :is(.bar, .segment, .legende)", ".chart .nulllinie"] { #expect(style.contains(pattern), "\(pattern)") }
    }

    // MARK: Rule „Diagramme“

    @Test func sourceWithoutFindings() {
        for source in [bar, twoRows, donut] {
            #expect(Rules.standard.check(Slide(id: "s", html: "<h2>T</h2>\n" + source)).isEmpty)
        }
    }

    @Test func hintWhenNotDrawnAreCan() {
        func hints(_ html: String) -> [Finding] {
            Rules.standard.check(Slide(id: "s", html: "<h2>T</h2>\n" + html)).filter { $0.rule == .charts }
        }
        let noNumber = bar.replacingOccurrences(of: "<td>30</td>", with: "<td>viel</td>")
        #expect(hints(noNumber).map(\.step) == [.toCheck])
        let negative = donut.replacingOccurrences(of: "<td>25</td>", with: "<td>-25</td>")
        #expect(hints(negative).count == 1)
        let many = "<table class=\"chart-donut\"><caption>x</caption><tr><td></td><th scope=\"col\">W</th></tr>"
            + (1...8).map { "<tr><th scope=\"row\">K\($0)</th><td>\($0)</td></tr>" }.joined() + "</table>"
        #expect(hints(many).count == 1)
        #expect(hints(bar).isEmpty)
    }

    @Test func tableWithoutHeadingIsAViolation() {
        let withoutHeader = #"<table class="chart-bar"><caption>x</caption><tr><td>a</td><td>1</td></tr></table>"#
        let findings = Rules.standard.check(Slide(id: "s", html: "<h2>T</h2>" + withoutHeader))
        #expect(findings.contains { $0.rule == .tables && $0.step == .violation })
    }

    // MARK: Gallery

    @Test func elementsInTheGallery() {
        let new: [SlidesElement] = [.barChart, .donutChart]
        #expect(new.map(\.name) == ["Balkendiagramm", "Donutdiagramm"])
        for element in new { #expect(element.group == "Daten") }
        let de = Deck(language: "de", slides: [])
        let en = Deck(language: "en", slides: [])
        for element in new {
            for deck in [de, en] {
                let html = "<h2>T</h2>\n" + element.html(in: deck)!
                #expect(Rules.standard.check(Slide(id: "s", html: html)).isEmpty, "\(element.name) \(deck.language)")
                #expect(Charts.prepare(html, language: deck.language).contains("<svg"), "\(element.name)")
            }
        }
    }

    @Test func classesInCatalogAndAgent() {
        let names = Classes.catalog.map(\.name)
        for className in ["chart-bar", "chart-bar-horizontal", "chart-bar-stacked", "chart-donut"] {
            #expect(names.contains(className), "\(className)")
            #expect(AgentContext.systemPrompt.contains(className), "\(className)")
        }
    }

    // MARK: Donut: label and content flush

    private let donutLong = """
    <table class="chart-donut">
      <caption>Startseiten mit zu geringem Textkontrast</caption>
      <tr><td></td><th scope="col">Prozent</th></tr>
      <tr><th scope="row">Unter 4,5 : 1</th><td>81</td></tr>
      <tr><th scope="row">Bestanden</th><td>19</td></tr>
    </table>
    """

    /// All value labels of the donut: x, anchor side and the width the text is set to.
    private func donutLabels(_ html: String) -> [(x: Double, end: Bool, length: Double)] {
        html.components(separatedBy: "<text class=\"wert").dropFirst().compactMap { part in
            let header = String(part.prefix(while: { $0 != ">" }))
            guard let x = Double(header.components(separatedBy: "x=\"").dropFirst().first?.prefix(while: { $0 != "\"" }) ?? ""),
                  let length = Double(header.components(separatedBy: "textLength=\"").dropFirst().first?.prefix(while: { $0 != "\"" }) ?? "")
            else { return nil }
            return (x, header.contains("text-anchor=\"end\""), length)
        }
    }

    @Test func leftLabelSetsTheTextOnAFixedWidth() {
        // The width of the text depends on the font; with textLength it is fixed, and the left edge is always right.
        let html = Charts.prepare(donutLong)
        let labels = donutLabels(html)
        #expect(labels.count == 2)
        #expect(html.contains("lengthAdjust=\"spacing\""))
    }

    @Test func donutStartsFlushWithTheLabel() {
        // Leftmost in the drawing sits either the ring or a value label – exactly at the edge, never before it and never with a gap.
        let html = Charts.prepare(donutLong)
        let links = donutLabels(html).filter(\.end).map { $0.x - $0.length }
        #expect(!links.isEmpty)
        #expect(abs((links.min() ?? 99) - 2) < 0.6, "\(links)")
        // The title sits at x=0 and is at most a few pixels away.
        #expect(html.contains(#"class="titel" x="0""#))
    }

    @Test func titleExistsNotMoreWidthAsNecessary() {
        // The drawing is as wide as its content, so that push-center and push-right put the donut at the right edge.
        let html = Charts.prepare(donutLong)
        let width = Double(html.components(separatedBy: "viewBox=\"0 0 ").dropFirst().first?.prefix(while: { $0 != " " }) ?? "") ?? 0
        #expect(width > 400 && width < 900, "\(width)")
    }
}
