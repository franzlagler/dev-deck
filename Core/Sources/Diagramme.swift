import Foundation

/// Charts: bars and donut (ADR 0042, line chart withdrawn for now: ADR 0044). The source is an ordinary table with `<caption>` and
/// header cells; on display and in the export the scaffold draws an SVG from it in the colors of the Theme and hides the
/// table only visually – for screen readers it remains the text alternative, the SVG is hidden from them.
/// The slide itself contains neither SVG nor colors.
public enum Charts {
    /// Estimated width of a text in drawing units (font 32 px).
    static func textWidth(_ text: String, bold: Bool) -> Double { Drawer.textWidth(text, bold: bold) }

    /// Class of the table = kind of chart (one class per variant, ADR 0024).
    enum Kind: String, CaseIterable {
        case bar = "chart-bar", barHorizontal = "chart-bar-horizontal", barStacked = "chart-bar-stacked"
        case donut = "chart-donut"
    }

    struct Row: Equatable {
        let name: String
        let values: [Double]
    }

    /// Where the label sits: left (default), centered or right (class push-center or push-right on the `<caption>`).
    enum TitlePosition: Equatable { case links, center, right }

    struct Total: Equatable {
        let label: String
        let value: String
    }

    struct Data: Equatable {
        let title: String
        /// If the `<caption>` comes after the rows or has `push-bottom`, the label appears below the chart.
        var titleBottom = false
        var titlePosition = TitlePosition.links
        let categories: [String]
        let rows: [Row]
        /// Total value of the donut from the `<tfoot>` row: label (row header) and value as text, freely chosen. `nil` without a footer row.
        var total: Total? = nil
        var allValues: [Double] { rows.flatMap(\.values) }
    }

    struct Scale: Equatable {
        let marks: [Double]
        var minimum: Double { marks.first ?? 0 }
        var maximum: Double { marks.last ?? 1 }
    }

    // MARK: Numbers and scale

    /// Reads a number in the notation of the deck language („1.234,5“ or „1,234.5“); `%` and currencies are dropped.
    static func number(_ text: String, language: String) -> Double? {
        var t = text.filter { !$0.isWhitespace && $0 != "\u{00A0}" }
        for character in ["%", "€", "$", "£"] { t = t.replacingOccurrences(of: character, with: "") }
        t = t.replacingOccurrences(of: "−", with: "-")
        guard !t.isEmpty else { return nil }
        if language.lowercased().hasPrefix("de") {
            if t.firstMatch(of: /^-?\d{1,3}(\.\d{3})+(,\d+)?$/) != nil {
                t = t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                t = t.replacingOccurrences(of: ",", with: ".")
            }
        } else if t.firstMatch(of: /^-?\d{1,3}(,\d{3})+(\.\d+)?$/) != nil {
            t = t.replacingOccurrences(of: ",", with: "")
        } else {
            t = t.replacingOccurrences(of: ",", with: ".")
        }
        guard t.firstMatch(of: /^-?\d+(\.\d+)?$/) != nil else { return nil }
        return Double(t)
    }

    /// Round axis ticks with about five steps; includes zero.
    static func scale(minimum: Double, maximum: Double) -> Scale {
        let bottom = min(minimum, 0), up = max(maximum, 0)
        let span = up - bottom
        guard span > 0 else { return Scale(marks: [0, 1]) }
        let raw = span / 5
        let power = pow(10, floor(log10(raw)))
        let step = ([1, 2, 2.5, 5, 10].map { $0 * power }.first { $0 >= raw * 0.999_999 }) ?? 10 * power
        let start = floor(bottom / step) * step
        let end = ceil(up / step) * step
        let count = Int((((end - start) / step)).rounded())
        return Scale(marks: (0...count).map { ((start + Double($0) * step) * 1_000_000).rounded() / 1_000_000 })
    }

    // MARK: Data

    static func kind(of table: HTMLElement) -> Kind? {
        let classes = (table.attribute("class") ?? "").split(separator: " ").map(String.init)
        return Kind.allCases.first { classes.contains($0.rawValue) }
    }

    /// First row: corner cell and names of the series; each further row: name of the category and one number per series.
    /// `nil` if the table cannot be read as a chart.
    static func data(from table: HTMLElement, language: String) -> Data? {
        func cells(_ line: HTMLElement) -> [HTMLElement] {
            line.childrenNode.compactMap { node in
                if case .element(let e) = node, e.name == "th" || e.name == "td" { return e }
                return nil
            }
        }
        // The footer row (`<tfoot>`) is not a category: it carries the total value of the donut.
        let footers = table.descendants("tfoot").flatMap { $0.descendants("tr") }
        let lines = table.descendants("tr").filter { line in !footers.contains { $0 === line } }
        guard lines.count >= 2 else { return nil }
        let header = cells(lines[0])
        guard header.count >= 2 else { return nil }
        let names = header.dropFirst().map(\.normalizedText)
        var categories: [String] = []
        var columns = Array(repeating: [Double](), count: names.count)
        for line in lines.dropFirst() {
            let z = cells(line)
            guard z.count == header.count else { return nil }
            categories.append(z[0].normalizedText)
            for (i, cell) in z.dropFirst().enumerated() {
                guard let value = number(cell.normalizedText, language: language) else { return nil }
                columns[i].append(value)
            }
        }
        let label = table.children("caption").first
        let classes = (label?.attribute("class") ?? "").split(separator: " ").map(String.init)
        let position: TitlePosition = classes.contains("push-center") ? .center : classes.contains("push-right") ? .right : .links
        let elements = table.childrenNode.compactMap { node -> HTMLElement? in
            if case .element(let e) = node { e } else { nil }
        }
        let firstLine = elements.firstIndex { ["tr", "thead", "tbody", "tfoot"].contains($0.name) }
        let place = label.flatMap { b in elements.firstIndex { $0 === b } }
        let bottom = classes.contains("push-bottom") || (place != nil && firstLine != nil && place! > firstLine!)
        let sum = footers.first.map(cells).flatMap { z in
            z.count >= 2 ? Total(label: z[0].normalizedText, value: z[1].normalizedText) : nil
        }
        return Data(title: label?.normalizedText ?? "", titleBottom: bottom, titlePosition: position, categories: categories,
                     rows: zip(names, columns).map { Row(name: $0, values: $1) }, total: sum)
    }

    // MARK: Processing

    /// Replaces each chart table with `<div class="chart">` containing the SVG and the visually hidden table.
    /// Tables that cannot be drawn stay visible unchanged.
    static func prepare(_ html: String, language: String = "de", radius: Double = 12, gap: Double = 8) -> String {
        guard html.contains("chart-") else { return html }
        return html.replacing(/<table\b([^>]*)>.*?<\/table>/.dotMatchesNewlines()) { hits in
            let total = String(hits.0)
            guard let table = HTMLFragment(total).root.children("table").first, let kind = kind(of: table),
                  let data = data(from: table, language: language),
                  let svg = Drawer(data: data, kind: kind, language: language, radius: radius, gap: gap).svg() else { return total }
            // Other classes of the table (push-bottom, push-right …) belong to the visible chart, not to the hidden table.
            let kindClasses = Set(Kind.allCases.map(\.rawValue))
            var further: [String] = []
            let hidden = total.replacing(/<table\b([^>]*?)class=(["'])([^"']*)\2/) { t in
                let classes = t.3.split(whereSeparator: \.isWhitespace).map(String.init)
                further = classes.filter { !kindClasses.contains($0) && $0 != "visually-hidden" }
                let own = classes.filter { kindClasses.contains($0) }
                return "<table\(t.1)class=\"\(own.joined(separator: " ")) visually-hidden\""
            }
            return "<div class=\"\((["chart"] + further).joined(separator: " "))\">\n\(svg)\n\(hidden)\n</div>"
        }
    }

    // MARK: Problems for the rule

    /// Reasons why a chart table cannot be drawn, or only poorly.
    static func problems(in table: HTMLElement, language: String) -> [String] {
        guard let kind = kind(of: table) else { return [] }
        let different = language.lowercased().hasPrefix("de") ? "en" : "de"
        guard let data = data(from: table, language: language) ?? data(from: table, language: different) else {
            return [L("Die Tabelle lässt sich nicht als Diagramm zeichnen: Jede Zelle außer den Köpfen braucht eine Zahl, und jede Zeile gleich viele Zellen.")]
        }
        let values = data.allValues
        switch kind {
        case .donut:
            let first = data.rows[0].values
            if first.contains(where: { $0 < 0 }) || first.reduce(0, +) <= 0 {
                return [L("Ein Donutdiagramm braucht Werte über null; negative Werte lassen sich nicht als Anteile zeigen.")]
            }
            if first.count > 6 {
                return [L("Ein Donutdiagramm mit mehr als sechs Teilen ist schwer zu lesen. Fasse kleine Teile zu „Sonstige“ zusammen.")]
            }
        case .barStacked:
            if values.contains(where: { $0 < 0 }) {
                return [L("Gestapelte Balken lassen sich mit negativen Werten nicht zeichnen.")]
            }
        case .bar, .barHorizontal:
            if values.count > 24 {
                return [L("Das Diagramm hat sehr viele Werte; die Beschriftungen können sich überdecken. Zeige weniger Werte oder teile es auf.")]
            }
        }
        return []
    }
}

// MARK: - Renderer

/// Produces the SVG in the pixels of the slide (slide width minus margin) so that font, lines and corners fit the
/// Tokens of the Theme directly. Colors exclusively as Theme tokens, every value labeled directly, never color alone.
private struct Drawer {
    let data: Charts.Data
    let kind: Charts.Kind
    let language: String
    /// Radius of the boxes from the Theme (px); bars round their ends with it.
    let radius: Double
    /// Gap between two donut segments (px, sum of both sides): the frame of the Theme needs room.
    var gap: Double = 8

    private let width = 1728.0, height = 620.0
    private let donutOuter = 210.0

    /// How far the donut labels extend left and right of the center of the ring (position by angle, width estimated from the
    /// text length). This way the drawing starts on the left exactly with what is visible, and the donut sits flush left.
    private var donutRange: (links: Double, right: Double) {
        let values = data.rows.first?.values ?? []
        let sum = values.reduce(0, +)
        var links = donutOuter, right = donutOuter, angle = -Double.pi / 2
        guard sum > 0 else { return (links, right) }
        for (i, value) in values.enumerated() where value > 0 {
            let end = angle + value / sum * 2 * .pi
            let center = (angle + end) / 2
            let text = Self.textWidth("\(data.categories[i]) \(Int((value / sum * 100).rounded())) %", bold: false)
            let x = (donutOuter + 30) * cos(center)
            if x >= 0 { right = max(right, x + text) } else { links = max(links, -x + text) }
            angle = end
        }
        return (links, right)
    }

    /// Width of the drawing: bars fill the slide, the donut is as wide as ring and labels (at least as wide as the
    /// chart label) so that it sits on the left and can be shifted with push-center or push-right.
    private var svgWidth: Double {
        guard kind == .donut else { return width }
        let range = donutRange
        return min(width, max(range.links + range.right + 4, Self.textWidth(data.title, bold: true)).rounded())
    }

    /// Width of a text in drawing units (font 32 px, SF Pro Text), estimated per character. The donut sets its labels with
    /// `textLength` exactly to this width: the left edge of the drawing then matches title and text, even if the font
    /// of the Theme runs slightly wider or narrower.
    static func textWidth(_ text: String, bold: Bool) -> Double {
        let narrow = Set("iljtfrI.,;:'!|"), wide = Set("mwMW@%"), upperLetters = CharacterSet.uppercaseLetters
        var em = 0.0
        for character in text {
            if character == " " { em += 0.26 }
            else if character.isNumber { em += 0.6 }
            else if character == "%" { em += 0.88 }
            else if narrow.contains(character) { em += 0.3 }
            else if wide.contains(character) { em += 0.86 }
            else if character.unicodeScalars.allSatisfy({ upperLetters.contains($0) }) { em += 0.66 }
            else { em += 0.55 }
        }
        return (em * 32 * (bold ? 1.04 : 1.02)).rounded(.up)
    }

    /// Center of the ring: on the left there is only as much room as the labels on the left need.
    private var donutCenterX: Double { donutRange.links + 2 }

    /// Where a centered label sits: for bars in the middle of the drawing, for the donut above the center of the ring
    /// (the segments left and right are labeled with different widths, the middle of the drawing would be off). A label
    /// wider than the space left of the ring moves to the right instead of being cut off.
    private var titleCenterX: Double {
        guard kind == .donut else { return svgWidth / 2 }
        let half = Self.textWidth(data.title, bold: true) / 2
        return min(max(donutCenterX, half), svgWidth - half)
    }

    /// Fill color per series and the color for text on it.
    private static let palette: [(fill: String, onIt: String)] = [
        ("var(--color-chart-1)", "var(--color-on-accent)"), ("var(--color-chart-2)", "var(--color-background)"),
        ("var(--color-chart-3)", "var(--color-background)"), ("var(--color-chart-4)", "var(--color-background)"),
        ("var(--color-chart-5)", "var(--color-background)"), ("var(--color-chart-6)", "var(--color-background)"),
    ]
    private func color(_ i: Int) -> (fill: String, onIt: String) { Self.palette[i % Self.palette.count] }

    private var german: Bool { language.lowercased().hasPrefix("de") }
    private var formatter: NumberFormatter {
        let f = NumberFormatter()
        f.locale = Locale(identifier: german ? "de_de" : "en_us")
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 0
        f.usesGroupingSeparator = true
        return f
    }
    private func text(_ value: Double) -> String { formatter.string(from: NSNumber(value: value)) ?? "\(value)" }
    private func number(_ value: Double) -> String { String(format: "%.1f", value) }
    private func masked(_ t: String) -> String { CodeBlock.masked(t) }

    func svg() -> String? {
        let content: String
        switch kind {
        case .bar, .barStacked:
            guard let part = vertical() else { return nil }
            content = part
        case .barHorizontal:
            guard let part = horizontal() else { return nil }
            content = part
        case .donut:
            guard let part = donut() else { return nil }
            content = part
        }
        // The label sits left, centered or right (push-… class on the <caption>); if the <caption> is at the end of the
        // table, it appears below the chart in a separate strip below the drawing area.
        let addition = data.titleBottom && !data.title.isEmpty ? 60.0 : 0
        let titleY = data.titleBottom ? height + 40 : 40.0
        func y(_ value: Double) -> String { value == 40 ? "40" : number(value) }
        let position: String = switch data.titlePosition {
        case .links: "x=\"0\" y=\"\(y(titleY))\""
        case .center: "x=\"\(number(titleCenterX))\" y=\"\(y(titleY))\" text-anchor=\"middle\""
        case .right: "x=\"\(number(svgWidth))\" y=\"\(y(titleY))\" text-anchor=\"end\""
        }
        let title = data.title.isEmpty ? "" : "<text class=\"titel\" \(position)>\(masked(data.title))</text>\n"
        // The donut gets its width as a style: the CSS stretches SVGs to the full width, and only with its own width can push-center
        // shift it.
        let style = kind == .donut ? " style=\"width: \(Int(svgWidth))px; max-width: 100%\"" : ""
        return "<svg viewBox=\"0 0 \(Int(svgWidth)) \(Int(height + addition))\"\(style) aria-hidden=\"true\" focusable=\"false\">\n\(title)\(content)</svg>"
    }

    private var up: Double { data.title.isEmpty || data.titleBottom ? 50 : 120 }
    private var multipleRows: Bool { data.rows.count > 1 }
    /// Bars with several series need a legend.
    private var legendNecessary: Bool { multipleRows }

    // MARK: Helpers

    private enum Page { case up, bottom, right, links }

    /// Bar with rounded ends on one side; the radius never exceeds half the width or the length.
    private func bar(x: Double, y: Double, b: Double, h: Double, page: Page?, color i: Int, className: String = "bar") -> String {
        let style = "style=\"fill: \(color(i).fill)\""
        guard let page, radius > 0 else {
            return "<rect class=\"\(className)\" x=\"\(number(x))\" y=\"\(number(y))\" width=\"\(number(b))\" height=\"\(number(h))\" \(style)/>\n"
        }
        let landscape = (page == .up || page == .bottom) ? b : h
        let length = (page == .up || page == .bottom) ? h : b
        let r = min(radius, landscape / 2, length)
        let rr = number(r)
        let d: String
        switch page {
        case .up:
            d = "M \(number(x)) \(number(y + h)) V \(number(y + r)) A \(rr) \(rr) 0 0 1 \(number(x + r)) \(number(y)) H \(number(x + b - r)) A \(rr) \(rr) 0 0 1 \(number(x + b)) \(number(y + r)) V \(number(y + h)) Z"
        case .bottom:
            d = "M \(number(x)) \(number(y)) V \(number(y + h - r)) A \(rr) \(rr) 0 0 0 \(number(x + r)) \(number(y + h)) H \(number(x + b - r)) A \(rr) \(rr) 0 0 0 \(number(x + b)) \(number(y + h - r)) V \(number(y)) Z"
        case .right:
            d = "M \(number(x)) \(number(y)) H \(number(x + b - r)) A \(rr) \(rr) 0 0 1 \(number(x + b)) \(number(y + r)) V \(number(y + h - r)) A \(rr) \(rr) 0 0 1 \(number(x + b - r)) \(number(y + h)) H \(number(x)) Z"
        case .links:
            d = "M \(number(x + b)) \(number(y)) H \(number(x + r)) A \(rr) \(rr) 0 0 0 \(number(x)) \(number(y + r)) V \(number(y + h - r)) A \(rr) \(rr) 0 0 0 \(number(x + r)) \(number(y + h)) H \(number(x + b)) Z"
        }
        return "<path class=\"\(className)\" d=\"\(d)\" \(style)/>\n"
    }

    private func legend() -> String {
        guard legendNecessary else { return "" }
        var x = 0.0
        var s = ""
        for (i, row) in data.rows.enumerated() {
            s += "<rect class=\"legende\" x=\"\(number(x))\" y=\"\(number(height - 40))\" width=\"28\" height=\"28\" rx=\"\(number(min(radius, 14)))\" style=\"fill: \(color(i).fill)\"/>\n"
            s += "<text x=\"\(number(x + 42))\" y=\"\(number(height - 16))\">\(masked(row.name))</text>\n"
            x += 90 + Double(row.name.count) * 18
        }
        return s
    }

    // MARK: Vertical: bars, stacked

    private func vertical() -> String? {
        let n = data.categories.count
        guard n > 0 else { return nil }
        let stack = kind == .barStacked
        if stack && data.allValues.contains(where: { $0 < 0 }) { return nil }
        let sums = (0..<n).map { i in data.rows.reduce(0) { $0 + $1.values[i] } }
        let highest = stack ? (sums.max() ?? 0) : (data.allValues.max() ?? 0)
        let scale = Charts.scale(minimum: stack ? 0 : (data.allValues.min() ?? 0), maximum: highest)
        // Room on the left for the axis numbers: they start flush with the title, not with a fixed offset.
        let character = Double(scale.marks.map { text($0).count }.max() ?? 2)
        let links = max(70.0, character * 16 + 24), right = 30.0
        let bottom = legendNecessary ? 130.0 : 76.0
        let plotWidth = width - links - right, plotHeight = height - up - bottom
        func y(_ w: Double) -> Double { up + plotHeight - (w - scale.minimum) / (scale.maximum - scale.minimum) * plotHeight }
        let band = plotWidth / Double(n)
        var s = ""
        for mark in scale.marks {
            if mark != 0 { s += "<line class=\"gitter\" x1=\"\(number(links))\" x2=\"\(number(links + plotWidth))\" y1=\"\(number(y(mark)))\" y2=\"\(number(y(mark)))\"/>\n" }
            s += "<text class=\"achse\" x=\"\(number(links - 20))\" y=\"\(number(y(mark) + 9))\" text-anchor=\"end\">\(text(mark))</text>\n"
        }
        let zeroLine = "<line class=\"nulllinie\" x1=\"\(number(links))\" x2=\"\(number(links + plotWidth))\" y1=\"\(number(y(0)))\" y2=\"\(number(y(0)))\"/>\n"
        for (i, name) in data.categories.enumerated() {
            let center = links + band * (Double(i) + 0.5)
            s += "<text class=\"achse\" x=\"\(number(center))\" y=\"\(number(up + plotHeight + 46))\" text-anchor=\"middle\">\(masked(name))</text>\n"
        }
        switch kind {
        case .barStacked:
            let widthBar = min(band * 0.5, 150)
            for i in 0..<n {
                var bottomEdge = 0.0
                let center = links + band * (Double(i) + 0.5)
                let visible = data.rows.indices.filter { data.rows[$0].values[i] > 0 }
                for (j, row) in data.rows.enumerated() where row.values[i] > 0 {
                    let value = row.values[i]
                    let header = y(bottomEdge + value), footer = y(bottomEdge)
                    let topmost = j == visible.last
                    s += bar(x: center - widthBar / 2, y: header, b: widthBar, h: footer - header, page: topmost ? .up : nil, color: j)
                    if footer - header >= 44 {
                        s += "<text class=\"wert\" x=\"\(number(center))\" y=\"\(number((header + footer) / 2 + 9))\" text-anchor=\"middle\" style=\"fill: \(color(j).onIt)\">\(text(value))</text>\n"
                    }
                    bottomEdge += value
                }
                s += "<text class=\"wert\" x=\"\(number(center))\" y=\"\(number(y(sums[i]) - 16))\" text-anchor=\"middle\">\(text(sums[i]))</text>\n"
            }
        default:
            let group = min(band * 0.62, 180.0 * Double(data.rows.count))
            let single = group / Double(data.rows.count)
            for i in 0..<n {
                let start = links + band * (Double(i) + 0.5) - group / 2
                for (j, row) in data.rows.enumerated() {
                    let value = row.values[i]
                    let x = start + Double(j) * single
                    let header = min(y(value), y(0)), heightBar = abs(y(value) - y(0))
                    s += bar(x: x + 4, y: header, b: max(single - 8, 2), h: heightBar, page: value >= 0 ? .up : .bottom, color: j)
                    let lowercase = single < 70 ? " klein" : ""
                    let labelY = value >= 0 ? header - 16 : header + heightBar + 38
                    s += "<text class=\"wert\(lowercase)\" x=\"\(number(x + single / 2))\" y=\"\(number(labelY))\" text-anchor=\"middle\">\(text(value))</text>\n"
                }
            }
        }
        // The zero line lies above the bars, not below them.
        s += zeroLine
        return s + legend()
    }

    // MARK: Horizontal bars

    private func horizontal() -> String? {
        let n = data.categories.count
        guard n > 0 else { return nil }
        let scale = Charts.scale(minimum: data.allValues.min() ?? 0, maximum: data.allValues.max() ?? 0)
        // Room on the left for the names: they start flush with the title; long names may grow up to 420 wide.
        let namesWidth = Double(data.categories.map(\.count).max() ?? 4) * 15 + 24
        let links = min(max(namesWidth, 90.0), 420.0), right = 130.0, bottom = legendNecessary ? 140.0 : 80.0
        let plotWidth = width - links - right, plotHeight = height - up - bottom
        func x(_ w: Double) -> Double { links + (w - scale.minimum) / (scale.maximum - scale.minimum) * plotWidth }
        let band = plotHeight / Double(n)
        var s = ""
        for mark in scale.marks {
            if mark != 0 { s += "<line class=\"gitter\" x1=\"\(number(x(mark)))\" x2=\"\(number(x(mark)))\" y1=\"\(number(up))\" y2=\"\(number(up + plotHeight))\"/>\n" }
            s += "<text class=\"achse\" x=\"\(number(x(mark)))\" y=\"\(number(up + plotHeight + 44))\" text-anchor=\"middle\">\(text(mark))</text>\n"
        }
        let group = min(band * 0.64, 70.0 * Double(data.rows.count)), single = group / Double(data.rows.count)
        for (i, name) in data.categories.enumerated() {
            let start = up + band * (Double(i) + 0.5) - group / 2
            s += "<text class=\"achse\" x=\"\(number(links - 20))\" y=\"\(number(up + band * (Double(i) + 0.5) + 9))\" text-anchor=\"end\">\(masked(name))</text>\n"
            for (j, row) in data.rows.enumerated() {
                let value = row.values[i]
                let y = start + Double(j) * single
                let links0 = min(x(value), x(0)), length = abs(x(value) - x(0))
                s += bar(x: links0, y: y + 3, b: length, h: max(single - 6, 2), page: value >= 0 ? .right : .links, color: j)
                let positive = value >= 0
                s += "<text class=\"wert\" x=\"\(number(positive ? links0 + length + 16 : links0 - 16))\" y=\"\(number(y + single / 2 + 9))\" text-anchor=\"\(positive ? "start" : "end")\">\(text(value))</text>\n"
            }
        }
        s += "<line class=\"nulllinie\" x1=\"\(number(x(0)))\" x2=\"\(number(x(0)))\" y1=\"\(number(up))\" y2=\"\(number(up + plotHeight))\"/>\n"
        return s + legend()
    }

    // MARK: Donut

    /// Ring segment with a gap to its neighbor and rounded corners (radius of the Theme, at most a third of the ring width).
    /// The frame comes from the stylesheet. `nil` if the segment is too narrow.
    private func segment(of start: Double, to end: Double, outer: Double, inside: Double, mx: Double, my: Double) -> String? {
        let r = min(radius, (outer - inside) / 3)
        let gap = self.gap / 2
        func p(_ rad: Double, _ w: Double) -> String { "\(number(mx + rad * cos(w))) \(number(my + rad * sin(w)))" }
        let d0 = gap / inside, d1 = gap / outer
        guard end - start - 2 * d0 > 0.02 else { return nil }
        let large0 = (end - start - 2 * d0) > .pi ? 1 : 0
        if r <= 0 {
            let a0i = start + d0, a1i = end - d0, a0a = start + d1, a1a = end - d1
            return "M \(p(outer, a0a)) A \(number(outer)) \(number(outer)) 0 \(large0) 1 \(p(outer, a1a)) L \(p(inside, a1i)) A \(number(inside)) \(number(inside)) 0 \(large0) 0 \(p(inside, a0i)) Z"
        }
        // Centers of the corner arcs: outside at radius aussen − r, inside at innen + r, each r away from the edge.
        let ca = outer - r, ci = inside + r
        let ta = asin(r / ca), ti = asin(r / ci)
        let a0 = start + d0, a1 = end - d0
        let w0a = a0 + ta, w1a = a1 - ta, w0i = a0 + ti, w1i = a1 - ti
        guard w1a > w0a, w1i > w0i else { return nil }
        let rr = number(r)
        let upperA = (w1a - w0a) > .pi ? 1 : 0, upperI = (w1i - w0i) > .pi ? 1 : 0
        return "M \(p(outer, w0a)) A \(number(outer)) \(number(outer)) 0 \(upperA) 1 \(p(outer, w1a))"
            + " A \(rr) \(rr) 0 0 1 \(p(ca * cos(ta), a1))"
            + " L \(p(ci * cos(ti), a1))"
            + " A \(rr) \(rr) 0 0 1 \(p(inside, w1i))"
            + " A \(number(inside)) \(number(inside)) 0 \(upperI) 0 \(p(inside, w0i))"
            + " A \(rr) \(rr) 0 0 1 \(p(ci * cos(ti), a0))"
            + " L \(p(ca * cos(ta), a0))"
            + " A \(rr) \(rr) 0 0 1 \(p(outer, w0a)) Z"
    }

    private func donut() -> String? {
        guard let row = data.rows.first else { return nil }
        let values = row.values
        let sum = values.reduce(0, +)
        guard sum > 0, !values.contains(where: { $0 < 0 }) else { return nil }
        let mx = donutCenterX, my = (height + up) / 2
        let outer = min(donutOuter, (height - up - 40) / 2), inside = outer * 0.72
        let largest = values.firstIndex(of: values.max() ?? 0)
        var s = ""
        var angle = -Double.pi / 2
        for (i, value) in values.enumerated() where value > 0 {
            let share = value / sum
            let end = angle + share * 2 * .pi
            let center = (angle + end) / 2
            func point(_ r: Double, _ a: Double) -> String { "\(number(mx + r * cos(a))) \(number(my + r * sin(a)))" }
            let path: String
            if share > 0.9999 {
                path = "M \(number(mx + outer)) \(number(my)) A \(number(outer)) \(number(outer)) 0 1 1 \(number(mx - outer)) \(number(my)) A \(number(outer)) \(number(outer)) 0 1 1 \(number(mx + outer)) \(number(my)) Z M \(number(mx + inside)) \(number(my)) A \(number(inside)) \(number(inside)) 0 1 0 \(number(mx - inside)) \(number(my)) A \(number(inside)) \(number(inside)) 0 1 0 \(number(mx + inside)) \(number(my)) Z"
            } else if let part = segment(of: angle, to: end, outer: outer, inside: inside, mx: mx, my: my) {
                path = part
            } else {
                let upper = share > 0.5 ? 1 : 0
                path = "M \(point(outer, angle)) A \(number(outer)) \(number(outer)) 0 \(upper) 1 \(point(outer, end)) L \(point(inside, end)) A \(number(inside)) \(number(inside)) 0 \(upper) 0 \(point(inside, angle)) Z"
            }
            s += "<path class=\"segment\" d=\"\(path)\" fill-rule=\"evenodd\" style=\"fill: \(color(i).fill)\"/>\n"
            let percent = Int((share * 100).rounded())
            let right = cos(center) >= 0
            let label = masked("\(data.categories[i]) \(percent) %")
            let strong = i == largest ? " stark" : ""
            let widthText = Self.textWidth("\(data.categories[i]) \(percent) %", bold: false)
            s += "<text class=\"wert\(strong)\" x=\"\(number(mx + (outer + 30) * cos(center)))\" y=\"\(number(my + (outer + 30) * sin(center) + 9))\" text-anchor=\"\(right ? "start" : "end")\" textLength=\"\(number(widthText))\" lengthAdjust=\"spacing\">\(label)</text>\n"
            angle = end
        }
        // The total value only appears if the table names it in a <tfoot> row: value large, label small below it.
        if let total = data.total {
            s += "<text class=\"summe\" x=\"\(number(mx))\" y=\"\(number(my + 8))\" text-anchor=\"middle\">\(masked(total.value))</text>\n"
            s += "<text class=\"achse\" x=\"\(number(mx))\" y=\"\(number(my + 52))\" text-anchor=\"middle\">\(masked(total.label))</text>\n"
        }
        return s
    }
}

/// Rule „Diagramme“: a chart table must be drawable and stay readable. Only a hint (ADR 0042).
struct ChartsRule: Rule {
    let id = RuleID.charts
    var standardStep: Finding.Step { .toCheck }

    func check(_ slide: Slide) -> [Finding] {
        HTMLFragment(slide.html).elements("table")
            .flatMap { Charts.problems(in: $0, language: "de") }
            .map { finding(slide, $0) }
    }
}
