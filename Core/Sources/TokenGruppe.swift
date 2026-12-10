import Foundation

/// Group of Tokens in the Theme editor. Each group has its own sample slides that show only what concerns it –
/// so the preview stays large enough, and new elements go on the slide of their group (or on another one).
public enum TokenGroup: String, CaseIterable, Sendable {
    case colors, font, sizes, spacing, boxes, charts, code

    public var name: String {
        let name = switch self {
        case .colors: "Farben"
        case .font: "Schrift"
        case .sizes: "Größen"
        case .spacing: "Abstände"
        case .boxes: "Kästen"
        case .charts: "Diagramme und Tabellen"
        case .code: "Code"
        }
        return Localization.display(name)
    }

    /// Sections in the Theme editor: usually one; for the boxes the callouts get a section of their own with
    /// one shared explanation instead of eight nearly identical descriptions, for the diagrams the tables.
    public var sections: [TokenSection] {
        if self == .font {
            // Fonts, then everything about the headings together, then the text.
            func section(_ title: String, _ names: [String]) -> TokenSection {
                TokenSection(title: Localization.display(title), tokens: tokens.filter { names.contains($0.name) }, footnote: nil)
            }
            return [section("Schriften", ["font-body", "font-heading", "font-code"]),
                    section("Überschriften", ["font-weight-heading", "letter-spacing-heading", "line-height-heading"]),
                    section("Text", ["line-height-text"])]
        }
        if self == .charts {
            let isTable: (TokenDefinition) -> Bool = { $0.name.hasPrefix("table-") }
            return [TokenSection(title: nil, tokens: tokens.filter { !isTable($0) }, footnote: nil),
                    TokenSection(title: Localization.display("Tabellen"), tokens: tokens.filter(isTable), footnote: nil)]
        }
        guard self == .boxes else { return [TokenSection(title: nil, tokens: tokens, footnote: nil)] }
        let isCallout: (TokenDefinition) -> Bool = { t in
            t.name == "callout-style" || CalloutVariant.allCases.contains { t.name.hasPrefix("color-\($0.rawValue)") }
        }
        return [TokenSection(title: nil, tokens: tokens.filter { !isCallout($0) }, footnote: nil),
                TokenSection(title: Localization.display("Callouts"), tokens: tokens.filter(isCallout),
                               footnote: Localization.display("Farbe: Streifen oder Rahmen und Symbol. Fläche: getönter Hintergrund."))]
    }

    /// The group's Tokens in schema order.
    public var tokens: [TokenDefinition] { TokenSchema.tokens.filter { $0.group == self } }

    /// Wrapper of the sample slides: content centered, columns do not stretch to full height.
    static let centered = #"<div style="height: 100%; display: flex; flex-direction: column; justify-content: center">"#

    /// Sample slides for a Theme: for the sizes they depend on the values (one slide if all steps fit at real size,
    /// otherwise two); otherwise they are the general ones.
    public func masterSlides(`for` theme: Theme) -> [Slide] {
        switch self {
        case .sizes: Self.sizesSlides(for: theme)
        case .spacing: []   // The spacings are shown by `abstandsSchemas(fuer:)`.
        default: masterSlides
        }
    }

    // MARK: Spacing schemas

    /// Three schemas for the spacings, drawn like those of the class reference (ADR 0051): gray surfaces for title and text, the spacing in
    /// the accent color, the content area dashed. The measurements are in true proportion to the slide: a 96 px margin is 96 of 1920 px.
    /// The app places the numbers above them; they are in `masse` as fractions of the slide.
    public func spacingSchemes(`for` theme: Theme) -> [SpacingSchema] {
        guard self == .spacing else { return [] }
        typealias F = ClassesSchema.Area
        func w(_ text: String) -> String { Localization.display(text) }
        func px(_ token: String) -> Double { Self.px(theme, token) }
        func number(_ token: String) -> String { "\(Int(px(token).rounded()))" }
        func fx(_ value: Double) -> Double { value / Double(SlidesScaffold.width) }
        func fy(_ value: Double) -> Double { value / Double(SlidesScaffold.height) }
        let rx = fx(px("space-slide")), ry = fy(px("space-slide"))

        // Only dimension lines with end ticks and the number, no surfaces. The lines have the real length in proportion to the slide.
        func horizontal(_ x: Double, _ y: Double, _ length: Double) -> [F] {
            [F(x: x, y: y, width: length, height: 0, kind: .strich, form: .line),
             F(x: x, y: y - 0.016, width: 0, height: 0.032, kind: .strich, form: .line),
             F(x: x + length, y: y - 0.016, width: 0, height: 0.032, kind: .strich, form: .line)]
        }
        func vertical(_ x: Double, _ y: Double, _ length: Double) -> [F] {
            [F(x: x, y: y, width: 0, height: length, kind: .strich, form: .line),
             F(x: x - 0.01, y: y, width: 0.02, height: 0, kind: .strich, form: .line),
             F(x: x - 0.01, y: y + length, width: 0.02, height: 0, kind: .strich, form: .line)]
        }

        func lines(x: Double, y: Double, width: Double, gap: Double = 0.034, height: Double = 0.02) -> [F] {
            [1.0, 0.96, 0.55].enumerated().map { i, share in
                F(x: x, y: y + Double(i) * gap, width: width * share, height: height, kind: .content)
            }
        }

        // Slide margin: the content area as an empty box, a dimension line to it at every edge. It starts a bit before the
        // slide edge and ends just before the box so that it sticks nowhere.
        let gapX = 0.008, gapY = 0.014, padX = 0.008, padY = 0.014
        let margin = SpacingSchema(
            title: "\(w("SlideMargin")) \(number("space-slide")) px",
            schema: ClassesSchema(areas: [
                F(x: rx, y: ry, width: 1 - 2 * rx, height: 1 - 2 * ry, kind: .box),
            ] + horizontal(gapX, 0.5, rx - gapX - padX) + horizontal(1 - rx + padX, 0.5, rx - gapX - padX)
              + vertical(0.5, gapY, ry - gapY - padY) + vertical(0.5, 1 - ry + padY, ry - gapY - padY)),
            dimensions: [
                .init(text: number("space-slide"), x: (gapX + rx - padX) / 2, y: 0.5 - 0.07, onAccent: false),
                .init(text: number("space-slide"), x: 1 - (gapX + rx - padX) / 2, y: 0.5 - 0.07, onAccent: false),
                .init(text: number("space-slide"), x: 0.5 + 0.04, y: (gapY + ry - padY) / 2, onAccent: false),
                .init(text: number("space-slide"), x: 0.5 + 0.04, y: 1 - (gapY + ry - padY) / 2, onAccent: false),
            ])

        // Block spacing: two paragraphs of three lines each, the last shorter; in the gap between them only the dimension line, the number beside it.
        // Paragraphs, line and number sit as a group centered on the slide.
        let band = fy(px("space-block"))
        let paragraph = 2 * 0.034 + 0.02
        let y0 = (1 - (2 * paragraph + band)) / 2
        let bb = 0.6, bx = (1 - (bb + 0.11)) / 2
        let yBand = y0 + paragraph
        let bracketX = bx + bb + 0.03
        let block = SpacingSchema(
            title: "\(w("BlockSpacing")) \(number("space-block")) px",
            schema: ClassesSchema(areas: lines(x: bx, y: y0, width: bb) + lines(x: bx, y: yBand + band, width: bb)
                                  + vertical(bracketX, yBand, band)),
            dimensions: [.init(text: number("space-block"), x: bracketX + 0.05, y: yBand + band / 2, onAccent: false)])

        // Column spacing: two boxes side by side; in the gap between them nothing, below it the dimension line with the number.
        let gap = fx(px("space-gap")), column = (1 - 2 * rx - gap) / 2
        let up = 0.2, height = 0.5
        let columns = SpacingSchema(
            title: "\(w("ColumnGap")) \(number("space-gap")) px",
            schema: ClassesSchema(areas: [
                F(x: rx, y: up, width: column, height: height, kind: .box),
                F(x: rx + column + gap, y: up, width: column, height: height, kind: .box),
            ] + horizontal(rx + column, up + height + 0.07, gap)),
            dimensions: [.init(text: number("space-gap"), x: rx + column + gap / 2, y: up + height + 0.14, onAccent: false)])
        return [margin, block, columns]
    }

    // MARK: Size slides

    /// The steps from top to bottom, from largest to smallest: step, usage on the left, and sample texts from long to short.
    /// Which text is used is decided by the width: for a large step only a short one fits.
    private static let sizesLines: [(step: SizeStep, role: String, heading: Bool, texts: [String])] = [
        (.xxxxl, "Große Zahl", true, ["42 % weniger", "42 %"]),
        (.xxxl, "Titelfolie", true, ["Barrierefreie Folien", "Barrierefrei", "Async"]),
        (.xxl, "Folientitel", true, ["Strukturierte Nebenläufigkeit", "Strukturierte Tasks", "Tasks"]),
        (.xl, "Überschrift", true, ["Klarer Lebenszyklus", "Lebenszyklus"]),
        (.lg, "Untertitel", false, ["Swift Concurrency ohne Callback-Chaos in der Praxis", "Swift Concurrency in der Praxis", "Concurrency"]),
        (.md, "Text", false, ["Wird der übergeordnete Task abgebrochen, enden auch alle seine Kinder.", "Kinder enden mit dem Eltern-Task."]),
        (.sm, "Quelle", false, ["Quelle: Swift Evolution, SE-0296, Structured Concurrency", "Quelle: SE-0296"]),
    ]
    private static let lineSpacing = 18.0
    /// Left column: step above the usage, right-aligned; plus the gap to the sample text.
    private static let captionColumn = 280.0
    private static let labelWidth = 280.0 + 40.0

    private static func px(_ theme: Theme, _ token: String) -> Double { Double(theme.value(token).dropLast(2)) ?? 0 }

    /// Height of a row at real size: font size times line height (headings and text each have one) plus spacing.
    private static func lineHeight(_ line: (step: SizeStep, role: String, heading: Bool, texts: [String]), _ theme: Theme) -> Double {
        let height = Double(theme.value(line.heading ? "line-height-heading" : "line-height-text")) ?? 1.3
        // The label on the left has two lines (step above the usage, set small) and determines the height for small steps.
        let label = 2 * theme.size(.sm) * 1.2
        return max(theme.size(line.step) * height, label) + lineSpacing
    }

    /// Height that all seven rows need at real size.
    public func requiredHeight(_ theme: Theme) -> Double {
        Self.sizesLines.map { Self.lineHeight($0, theme) }.reduce(0, +)
    }

    /// One slide if all steps fit within the margin, otherwise two: the large ones (4xl, 3xl) and the rest.
    private static func sizesSlides(`for` theme: Theme) -> [Slide] {
        func w(_ text: String) -> String { Localization.display(text) }
        let available = Double(SlidesScaffold.height) - 2 * px(theme, "space-slide")
        let textWidth = Double(SlidesScaffold.width) - 2 * px(theme, "space-slide") - labelWidth - 40
        let header = #"<h2 class="visually-hidden">\#(w("Größsteps"))</h2>"# + "\n"
        let headingStyle = "font-family: var(--font-heading); font-weight: var(--font-weight-heading); letter-spacing: var(--letter-spacing-heading); line-height: var(--line-height-heading)"

        func line(_ z: (step: SizeStep, role: String, heading: Bool, texts: [String])) -> String {
            // The longest text that fits the width (rough estimate of character width).
            let factor = z.heading ? 0.62 : 0.52
            let width = theme.size(z.step) * factor
            let text = z.texts.map(w).first { Double($0.count) * width <= textWidth } ?? w(z.texts.last ?? "")
            let classes = z.step == .lg ? "\(z.step.className) muted" : z.step.className
            let style = "margin: 0; white-space: nowrap" + (z.heading ? "; \(headingStyle)" : "")
            let margin = Int(lineSpacing / 2)
            return """
              <p class="muted size-sm" style="margin: 0; padding: \(margin)px 40px \(margin)px 0; text-align: right; line-height: 1.2"><strong style="font-family: var(--font-code); color: var(--color-text)">\(z.step.rawValue)</strong><br>\(w(z.role))</p>
              <p class="\(classes)" style="\(style); padding: \(margin)px 0 \(margin)px 40px">\(text)</p>
            """
        }
        func slide(_ id: String, _ lines: ArraySlice<(step: SizeStep, role: String, heading: Bool, texts: [String])>) -> Slide {
            // All rows in one grid: the line between the columns is a single stroke over the whole height (background),
            // not a border per row that would break at the row boundaries.
            let lineStyle = "background: linear-gradient(var(--color-box-border), var(--color-box-border)) \(Int(captionColumn))px 0 / 2px 100% no-repeat"
            let grid = #"<div style="display: grid; grid-template-columns: \#(Int(captionColumn))px 1fr; align-items: center; \#(lineStyle)">"#
            return Slide(id: id, html: header + centered + "\n" + grid + "\n" + lines.map(line).joined(separator: "\n") + "\n</div>\n</div>")
        }
        let all = sizesLines[...]
        let need = sizesLines.map { lineHeight($0, theme) }.reduce(0, +)
        guard need > available else { return [slide("sizes", all)] }
        return [slide("sizes-upper", all.prefix(2)), slide("sizes-lowercase", all.dropFirst(2))]
    }

    /// Sample slides of the preview; several if a single one would get too full. Each without Befunde. Kept calm:
    /// little content, centered, no visible title that only repeats the group name.
    public var masterSlides: [Slide] {
        // Texts in the app language: the preview belongs to the UI, not to a deck.
        func w(_ text: String) -> String { Localization.display(text) }
        func slide(_ id: String, title: String, visible: Bool = false, _ content: String) -> Slide {
            let h1 = visible ? "" : #"<h2 class="visually-hidden">\#(w(title))</h2>"# + "\n"
            return Slide(id: id, html: h1 + Self.centered + "\n" + content + "\n</div>")
        }
        // Content as from a developer talk about Swift Concurrency – this way you see the Theme on real slides.
        switch self {
        case .colors:
            // All colors in one real slide: title and subtitle, text with link and source, below it surface and accent.
            let link = #"<a href="https://www.swift.org/documentation/">\#(w("the Swift-Documentation"))</a>"#
            return [slide("colors", title: "Farben", visible: true, """
            <hgroup>
              <h2>\(w("Async/Await in the Practice"))</h2>
              <p>\(w("Swift Concurrency without Callback-Chaos"))</p>
            </hgroup>
            <p>\(L("Structured Concurrencyäfrequency makes asynchronous Code readable – more toIt in \(link)."))</p>
            <p class="muted">\(w("Source: Swift Evolution, SE-0296"))</p>
            <ul class="group-horizontal">
              <li>\(w("Callbacks"))</li>
              <li><mark>async/await</mark></li>
            </ul>
            """)]
        case .font:
            // A single slide as from a talk: title with subtitle (the title wraps so you can see the line height),
            // a paragraph with a bold word, inline code and link, a list, a code block with the characters by which you tell fonts
            // apart (0 O, 1 l I), and the source as secondary text. All three fonts are thus in use.
            let bold = "<strong>\(w("clear Lifecycle"))</strong>"
            let link = #"<a href="https://www.swift.org/documentation/">\#(w("the Swift-Documentation"))</a>"#
            let group = "<code>withTaskGroup</code>"
            return [slide("font", title: "Schrift", visible: true, """
            <hgroup>
              <h2>\(w("Why structured Concurrencyäfrequency Failure früher visible makes"))</h2>
              <p>\(w("Swift Concurrency without Callback-Chaos"))</p>
            </hgroup>
            <p>\(L("Tasks have a \(bold): Is the üparent Task cancelled, ends also all Children – see \(link)."))</p>
            <ul>
              <li>\(L("\(group) waits on all Children"))</li>
              <li>\(w("Abort `is` automatically passedOn"))</li>
            </ul>
            <pre><code class="language-swift">try await group.next()   // 0 O · 1 l I → { }</code></pre>
            <p class="muted size-sm">\(w("Source: Swift Evolution, SE-0296"))</p>
            """)]
        case .sizes:
            return Self.sizesSlides(for: .standard)
        case .spacing:
            return []
        case .boxes:
            let actor = "<code>@MainActor</code>"
            let texts = [CalloutVariant.info: w("Verfügbar ab Swift 5.5"), .success: w("Alle Tests laufen parallel durch"),
                         .warning: w("Data Races sind ab Swift 6 Fehler"), .error: w("Typ ist nicht Sendable")]
            return [slide("boxes", title: "Kästen", """
            <ol class="flow-horizontal">
              <li>Build</li>
              <li><mark>Test</mark></li>
              <li>Deploy</li>
            </ol>
            <div class="columns">
              <div class="box" style="align-content: center"><p>\(L("UI-Code läuft on the \(actor)"))</p></div>
              <pre><code>try await api.fetch()</code></pre>
            </div>
            """), slide("callouts", title: "Callouts", CalloutVariant.allCases.map {
                #"<div class="callout-\#($0.rawValue)"><p>\#(texts[$0] ?? "")</p></div>"#
            }.joined(separator: "\n"))]
        case .charts:
            func line(_ name: String, _ values: [Int]) -> String {
                "  <tr>\n    <th scope=\"row\">\(name)</th>\n" + values.map { "    <td>\($0)</td>\n" }.joined() + "  </tr>\n"
            }
            let rows = (1...3).map { "    <th scope=\"col\">\(w("Row \($0)"))</th>\n" }.joined()
            let bar = "<table class=\"chart-bar\">\n  <caption>\(w("Revenue je Quarter"))</caption>\n  <tr>\n    <td></td>\n\(rows)  </tr>\n"
                + line("Q1", [30, 22, 14]) + line("Q2", [50, 31, 20]) + line("Q3", [38, 40, 26]) + "</table>"
            let parts = (1...6).map { line(w("Reihe \($0)"), [[30, 22, 18, 14, 10, 6][$0 - 1]]) }.joined()
            let donut = "<table class=\"chart-donut push-center\">\n  <caption class=\"push-center\">\(w("Shares"))</caption>\n  <tr>\n    <td></td>\n    <th scope=\"col\">\(w("Share"))</th>\n  </tr>\n" + parts + "  <tfoot>\n    <tr>\n      <th scope=\"row\">\(w("Total"))</th>\n      <td>100 %</td>\n    </tr>\n  </tfoot>\n</table>"
            let header = "  <tr>\n    <th scope=\"col\">\(w("Quarter"))</th>\n    <th scope=\"col\">\(w("Row 1"))</th>\n    <th scope=\"col\">\(w("Row 2"))</th>\n  </tr>\n"
            func row(_ q: String, _ a: Int, _ b: Int) -> String {
                "  <tr>\n    <th scope=\"row\">\(q)</th>\n    <td>\(a)</td>\n    <td>\(b)</td>\n  </tr>\n"
            }
            let table = "<table>\n  <caption>\(w("Revenue je Quarter"))</caption>\n" + header + row("Q1", 30, 22) + row("Q2", 50, 31) + row("Q3", 38, 40) + "</table>"
            return [slide("charts-bar", title: "Diagramme", bar), slide("charts-donut", title: "Donutdiagramm", donut), slide("charts-table", title: "Tabelle", table)]
        case .code:
            return [slide("code", title: "Code", """
            <pre><code class="language-swift">// \(w("Lädt all Presentäge parallel"))
            func loadTalks(_ ids: [Talk.ID]) async throws -&gt; [Talk] {
                try await withThrowingTaskGroup(of: Talk.self) { group in
                    for id in ids { group.addTask { try await api.talk(id) } }
                    return try await group.reduce(into: []) { $0.append($1) }
                }
            }</code></pre>
            """)]
        }
    }
}

/// Section of a Token group in the Theme editor; without a title the group's name applies.
public struct TokenSection: Equatable, Sendable {
    public let title: String?
    public let tokens: [TokenDefinition]
    public let footnote: String?
}

/// A spacing schema with title and the numbers the app places above it (fractions of the slide, center of the number).
public struct SpacingSchema: Equatable, Sendable {
    public struct Mass: Equatable, Sendable {
        public let text: String
        public let x: Double, y: Double
        /// Sits on an accent surface (font „Text auf Akzent“) or beside it.
        public let onAccent: Bool
    }
    public let title: String
    public let schema: ClassesSchema
    public let dimensions: [Mass]
    /// Without rounded corners (the slide margin: stripes and content area are pure rectangles).
    public var angular = false
}
