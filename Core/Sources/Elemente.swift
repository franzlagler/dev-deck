import Foundation

/// Element: a piece of HTML inserted via „Einfügen“ at the cursor position of a slide –
/// with accessible markup and placeholders. After insertion it is ordinary HTML.
public enum SlidesElement: String, CaseIterable, Sendable {
    case list, numberedList, descriptionList, quote, image, imageWithCaption, video, table, codeBlock
    case barChart, donutChart
    case box, callout, flow, group, hierarchy, cycle, matrix, pyramid, comparison, columns

    public static let groups = ["Text", "Medien", "Daten", "Bausteine", "Anordnung"]

    /// Name of a group in the app language; the group keys themselves are German source texts.
    public static func groupsName(_ group: String) -> String { Localization.display(group) }

    public var name: String { Localization.display(sourceName) }

    private var sourceName: String {
        switch self {
        case .list: "Liste"
        case .numberedList: "Nummerierte Liste"
        case .descriptionList: "Beschreibungsliste"
        case .quote: "Zitat"
        case .image: "Bild"
        case .imageWithCaption: "Bild mit Bildunterschrift"
        case .video: "Video"
        case .table: "Tabelle"
        case .codeBlock: "Code-Block"
        case .barChart: "Balkendiagramm"
        case .donutChart: "Donutdiagramm"
        case .box: "Kasten"
        case .callout: "Callout"
        case .flow: "Ablauf"
        case .group: "Gruppe"
        case .hierarchy: "Hierarchie"
        case .cycle: "Zyklus"
        case .matrix: "Matrix"
        case .pyramid: "Pyramide"
        case .comparison: "Vergleich"
        case .columns: "Spalten"
        }
    }

    public var group: String {
        switch self {
        case .list, .numberedList, .descriptionList, .quote: "Text"
        case .image, .imageWithCaption, .video: "Medien"
        case .table, .codeBlock, .barChart, .donutChart: "Daten"
        case .box, .callout, .flow, .group, .hierarchy, .cycle, .matrix, .pyramid, .comparison: "Bausteine"
        case .columns: "Anordnung"
        }
    }

    /// Short description in the list below the name.
    public var description: String { Localization.display(sourceDescription) }

    private var sourceDescription: String {
        switch self {
        case .list: "Aufzählung mit Punkten"
        case .numberedList: "Schritte in fester Reihenfolge"
        case .descriptionList: "Begriffe mit Erklärung"
        case .quote: "Zitat mit Quelle"
        case .image: "Bild aus den Medien des Decks"
        case .imageWithCaption: "Bild mit Beschriftung darunter"
        case .video: "Mit Untertiteln oder Beschreibung"
        case .table: "Mit Kopfzellen und Beschriftung"
        case .codeBlock: "Code mit Hervorhebung und Schritten"
        case .barChart: "Werte als Balken, aus einer Tabelle"
        case .donutChart: "Anteile am Ganzen, aus einer Tabelle"
        case .box: "Umrandeter Inhalt"
        case .callout: "Getönter Hinweis: Info, Erfolg, Warnung oder Fehler"
        case .flow: "Schritte mit Pfeilen"
        case .group: "Kästen nebeneinander"
        case .hierarchy: "Baum aus verschachtelten Listen"
        case .cycle: "Schritte im Kreislauf"
        case .matrix: "Vier Felder aus zwei Achsen"
        case .pyramid: "Ebenen, die aufeinander aufbauen"
        case .comparison: "Optionen mit gleichen Kriterien"
        case .columns: "Inhalt nebeneinander"
        }
    }

    /// Hint in the gallery, e.g. how to get a variant.
    public var hint: String? { sourceHint.map(Localization.display) }

    private var sourceHint: String? {
        switch self {
        case .flow: #"Untereinander: class="flow-vertical""#
        case .barChart: #"Waagerecht: class="chart-bar-horizontal", gestapelt: class="chart-bar-stacked""#
        default: nil
        }
    }

    /// Image, table and code block need input, otherwise a Befund or nothing useful would result.
    public var needsDialog: Bool {
        switch self {
        case .image, .imageWithCaption, .video, .table, .codeBlock, .callout: true
        default: false
        }
    }

    /// Additional search words, also English, so that „table“ or „img“ lead to the target.
    private var searchTerms: String {
        switch self {
        case .list: "aufzählung list ul bullet"
        case .numberedList: "ol numbered nummer"
        case .descriptionList: "dl dt dd description definition glossar begriff term"
        case .quote: "quote blockquote"
        case .image: "image img picture foto"
        case .imageWithCaption: "figure caption figcaption"
        case .video: "video film movie mp4 captions untertitel"
        case .table: "table"
        case .codeBlock: "pre snippet"
        case .barChart: "chart bar balken diagramm säulen"
        case .donutChart: "chart donut torte kreis pie diagramm anteile"
        case .box: "box"
        case .callout: "hinweis note info success erfolg warning warnung achtung error fehler danger alert"
        case .flow: "flow flow-horizontal flow-vertical schritte prozess"
        case .group: "group group-horizontal group-vertical"
        case .hierarchy: "hierarchy baum tree"
        case .cycle: "cycle kreislauf kreis loop zirkel"
        case .matrix: "matrix 2x2 quadrant felder achsen"
        case .pyramid: "pyramid ebenen stufen schichten"
        case .comparison: "comparison compare gegenüberstellung versus vs"
        case .columns: "columns"
        }
    }

    /// Elements whose name or search words begin with all entered words.
    public static func search(_ input: String) -> [SlidesElement] {
        let requests = input.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        guard !requests.isEmpty else { return allCases }
        return allCases.filter { element in
            let words = (element.name + " " + element.searchTerms).lowercased()
                .split { $0.isWhitespace || $0 == "-" }.map(String.init)
            return requests.allSatisfy { request in words.contains { $0.hasPrefix(request) } }
        }
    }

    // MARK: HTML

    /// HTML of the elements without a dialog; `nil` for image, table and code block.
    public func html(in deck: Deck) -> String? {
        let p = Placeholder(german: deck.language.lowercased().hasPrefix("de"))
        switch self {
        case .list:
            return "<ul>\n  <li>\(p.point1)</li>\n  <li>\(p.point2)</li>\n</ul>"
        case .numberedList:
            return "<ol>\n  <li>\(p.step1)</li>\n  <li>\(p.step2)</li>\n</ol>"
        case .descriptionList:
            return "<dl>\n  <dt>\(p.term1)</dt>\n  <dd>\(p.explanation1)</dd>\n  <dt>\(p.term2)</dt>\n  <dd>\(p.explanation2)</dd>\n</dl>"
        case .quote:
            return "<figure>\n  <blockquote>\n    <p>\(p.quote)</p>\n  </blockquote>\n  <figcaption>– \(p.source)</figcaption>\n</figure>"
        case .box:
            return "<div class=\"box\">\n  <p>\(p.box)</p>\n</div>"
        case .flow:
            return "<ol class=\"flow-horizontal\">\n  <li>\(p.step1)</li>\n  <li>\(p.step2)</li>\n  <li>\(p.step3)</li>\n</ol>"
        case .group:
            return "<ul class=\"group-horizontal\">\n  <li>\(p.first)</li>\n  <li>\(p.second)</li>\n  <li>\(p.third)</li>\n</ul>"
        case .hierarchy:
            return "<ul class=\"hierarchy\">\n  <li>\(p.up)\n    <ul>\n      <li>\(p.left)</li>\n      <li>\(p.right)</li>\n    </ul>\n  </li>\n</ul>"
        case .barChart:
            return chartTable("chart-bar", p.revenueTitle, rows: [p.year], lines: [("Q1", [30]), ("Q2", [50]), ("Q3", [38]), ("Q4", [62])])
        case .donutChart:
            return chartTable("chart-donut", p.sharesTitle, rows: [p.share],
                                   lines: [(p.optionA, [50]), (p.optionB, [30]), (p.optionC, [20])])
        case .cycle:
            return "<ol class=\"cycle\">\n  <li>\(p.step1)</li>\n  <li>\(p.step2)</li>\n  <li>\(p.step3)</li>\n</ol>"
        case .pyramid:
            return "<ol class=\"pyramid\">\n  <li>\(p.peak)</li>\n  <li>\(p.center)</li>\n  <li>\(p.basis)</li>\n</ol>"
        case .matrix:
            return """
            <table class="matrix">
              <caption>\(p.matrixTitle)</caption>
              <tr>
                <td></td>
                <th scope="col">\(p.littleEffort)</th>
                <th scope="col">\(p.highEffort)</th>
              </tr>
              <tr>
                <th scope="row">\(p.highUse)</th>
                <td>\(p.fieldImmediately)</td>
                <td>\(p.fieldPlan)</td>
              </tr>
              <tr>
                <th scope="row">\(p.littleUse)</th>
                <td>\(p.fieldAside)</td>
                <td>\(p.fieldAvoid)</td>
              </tr>
            </table>
            """
        case .comparison:
            return """
            <table class="comparison">
              <caption>\(p.comparisonTitle)</caption>
              <tr>
                <td></td>
                <th scope="col">\(p.optionA)</th>
                <th scope="col">\(p.optionB)</th>
              </tr>
              <tr>
                <th scope="row">\(p.criterion1)</th>
                <td>\(p.value)</td>
                <td>\(p.value)</td>
              </tr>
              <tr>
                <th scope="row">\(p.criterion2)</th>
                <td>\(p.value)</td>
                <td>\(p.value)</td>
              </tr>
            </table>
            """
        case .columns:
            return "<div class=\"columns\">\n  <div>\n    <p>\(p.column1)</p>\n  </div>\n  <div>\n    <p>\(p.column2)</p>\n  </div>\n</div>"
        case .image, .imageWithCaption, .video, .table, .codeBlock, .callout:
            return nil
        }
    }

    /// Source of a chart (ADR 0042): table with caption, header row and header column.
    private func chartTable(_ className: String, _ title: String, rows: [String], lines: [(String, [Int])]) -> String {
        var html = "<table class=\"\(className)\">\n  <caption>\(title)</caption>\n  <tr>\n    <td></td>\n"
        for row in rows { html += "    <th scope=\"col\">\(row)</th>\n" }
        html += "  </tr>\n"
        for (name, values) in lines {
            html += "  <tr>\n    <th scope=\"row\">\(name)</th>\n"
            for value in values { html += "    <td>\(value)</td>\n" }
            html += "  </tr>\n"
        }
        return html + "</table>"
    }

    /// Table with header cells (`scope`) and optional caption; 1–20 rows, 1–10 columns.
    public static func table(lines: Int, columns: Int, label: String, headerRow: Bool, headerColumn: Bool,
                               in deck: Deck) -> String {
        let p = Placeholder(german: deck.language.lowercased().hasPrefix("de"))
        let lines = min(max(lines, 1), 20), columns = min(max(columns, 1), 10)
        var html = "<table>\n"
        let title = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty { html += "  <caption>\(CodeBlock.masked(title))</caption>\n" }
        if headerRow {
            html += "  <tr>\n"
            if headerColumn { html += "    <td></td>\n" }
            for s in 1...columns { html += "    <th scope=\"col\">\(p.column) \(s)</th>\n" }
            html += "  </tr>\n"
        }
        for z in 1...lines {
            html += "  <tr>\n"
            if headerColumn { html += "    <th scope=\"row\">\(p.line) \(z)</th>\n" }
            for _ in 1...columns { html += "    <td>–</td>\n" }
            html += "  </tr>\n"
        }
        return html + "</table>"
    }

    /// Callout of the chosen variant – without a label: the app sets it with the icon in front (ADR 0026).
    /// The text comes from the same editor as the notes (Markdown: paragraphs, lists, bold, italic; everything else
    /// escaped). A placeholder without its own text.
    public static func callout(_ variant: CalloutVariant, text: String, in deck: Deck) -> String {
        let p = Placeholder(german: deck.language.lowercased().hasPrefix("de"))
        let own = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let content = own.isEmpty ? "<p>\(p.hintText)</p>" : NotesHTML.html(own)
        let indented = content.split(separator: "\n").map { "  " + $0 }.joined(separator: "\n")
        return "<div class=\"callout-\(variant.rawValue)\">\n\(indented)\n</div>"
    }

    /// Image with caption; text alternative from the medium.
    public static func imageWithCaption(medium: String, caption: String, in deck: Deck) -> String {
        let p = Placeholder(german: deck.language.lowercased().hasPrefix("de"))
        let text = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        return "<figure>\n  \(deck.imageHTML(forMedium: medium))\n  <figcaption>\(text.isEmpty ? p.caption : CodeBlock.masked(text))</figcaption>\n</figure>"
    }
}

/// Variant of a callout; the raw value is the class in the HTML.
public enum CalloutVariant: String, CaseIterable, Sendable {
    case info, success = "success", warning = "warning", error = "error"

    public var name: String {
        let name = switch self {
        case .info: "Info"
        case .success: "Erfolg"
        case .warning: "Warnung"
        case .error: "Fehler"
        }
        return Localization.display(name)
    }

    /// Label in the language of a deck – for the icon the app puts in front of the callout (ADR 0026).
    public func label(language: String) -> String {
        let p = Placeholder(german: language.lowercased().hasPrefix("de"))
        return switch self {
        case .info: p.info
        case .success: p.success
        case .warning: p.warning
        case .error: p.error
        }
    }

    /// Labels in all app languages – to recognize an earlier visible label.
    static var knownLabels: [CalloutVariant: [String]] {
        Dictionary(uniqueKeysWithValues: allCases.map { ($0, [$0.label(language: "de"), $0.label(language: "en")]) })
    }
}

private struct Placeholder {
    let german: Bool
    private func t(_ de: String, _ en: String) -> String { german ? de : en }

    var point1: String { t("Erster Punkt", "First point") }
    var point2: String { t("Zweiter Punkt", "Second point") }
    var step1: String { t("Erster Schritt", "First step") }
    var step2: String { t("Zweiter Schritt", "Second step") }
    var step3: String { t("Dritter Schritt", "Third step") }
    var term1: String { t("Erster Begriff", "First term") }
    var explanation1: String { t("Erklärung des ersten Begriffs", "Explanation of the first term") }
    var term2: String { t("Zweiter Begriff", "Second term") }
    var explanation2: String { t("Erklärung des zweiten Begriffs", "Explanation of the second term") }
    var quote: String { t("Zitat", "Quote") }
    var source: String { t("Quelle", "Source") }
    var box: String { t("Inhalt des Kastens", "Box content") }
    var info: String { t("Info", "Info") }
    var success: String { t("Erfolg", "Success") }
    var warning: String { t("Warnung", "Warning") }
    var error: String { t("Fehler", "Error") }
    var hintText: String { t("Text des Hinweises", "Text of the callout") }
    var first: String { t("Erstes", "First") }
    var second: String { t("Zweites", "Second") }
    var third: String { t("Drittes", "Third") }
    var up: String { t("Oben", "Top") }
    var peak: String { t("Spitze", "Top") }
    var center: String { t("Mitte", "Middle") }
    var basis: String { t("Basis", "Base") }
    var matrixTitle: String { t("Aufwand und Nutzen", "Effort and value") }
    var littleEffort: String { t("Wenig Aufwand", "Low effort") }
    var highEffort: String { t("Viel Aufwand", "High effort") }
    var highUse: String { t("Hoher Nutzen", "High value") }
    var littleUse: String { t("Geringer Nutzen", "Low value") }
    var fieldImmediately: String { t("Sofort umsetzen", "Do now") }
    var fieldPlan: String { t("Planen", "Plan") }
    var fieldAside: String { t("Nebenbei", "Fill-in") }
    var fieldAvoid: String { t("Vermeiden", "Avoid") }
    var comparisonTitle: String { t("Vergleich", "Comparison") }
    var optionA: String { t("Option A", "Option A") }
    var optionB: String { t("Option B", "Option B") }
    var criterion1: String { t("Erstes Kriterium", "First criterion") }
    var criterion2: String { t("Zweites Kriterium", "Second criterion") }
    var value: String { t("Wert", "Value") }
    var revenueTitle: String { t("Umsatz je Quartal", "Revenue per quarter") }
    var year: String { t("2025", "2025") }
    var sharesTitle: String { t("Anteile", "Shares") }
    var share: String { t("Anteil", "Share") }
    var optionC: String { t("Option C", "Option C") }
    var left: String { t("Links", "Left") }
    var right: String { t("Rechts", "Right") }
    var column1: String { t("Erste Spalte", "First column") }
    var column2: String { t("Zweite Spalte", "Second column") }
    var column: String { t("Spalte", "Column") }
    var line: String { t("Zeile", "Row") }
    var caption: String { t("Bildunterschrift", "Caption") }
}

/// Inserts HTML at a cursor position (UTF-16, like NSTextView) into the HTML of a slide:
/// on its own line, indented like the surroundings, never in the middle of a tag or a code block.
public enum Insert {
    public struct Result: Equatable, Sendable {
        public let html: String
        /// Position directly after the inserted element.
        public let cursor: Int
    }

    /// - Parameter cursor: last set cursor position; `nil` inserts at the end.
    public static func addA(_ element: String, in html: String, cursor: Int?) -> Result {
        let text = html as NSString
        let length = text.length
        guard length > 0 else { return Result(html: element, cursor: (element as NSString).length) }
        var pos = min(max(cursor ?? length, 0), length)

        func last(_ pattern: String, before place: Int) -> Int? {
            let r = text.range(of: pattern, options: .backwards, range: NSRange(location: 0, length: place))
            return r.location == NSNotFound ? nil : r.location
        }
        func next(_ pattern: String, from place: Int) -> Int? {
            let r = text.range(of: pattern, options: [], range: NSRange(location: place, length: length - place))
            return r.location == NSNotFound ? nil : r.location
        }

        // In a code block: after </pre>.
        if let pre = last("<pre", before: pos), pre > (last("</pre>", before: pos) ?? -1) {
            pos = next("</pre>", from: pos).map { $0 + 6 } ?? length
        }
        // In a tag: after its >.
        if let on = last("<", before: pos), on > (last(">", before: pos) ?? -1) {
            pos = next(">", from: pos).map { $0 + 1 } ?? length
        }

        let linesStart = (last("\n", before: pos) ?? -1) + 1
        let linesEnd = next("\n", from: pos) ?? length
        func indent(from start: Int) -> String {
            var e = ""
            var i = start
            while i < length, let z = UnicodeScalar(text.character(at: i)), z == " " || z == "\t" {
                e.append(Character(z)); i += 1
            }
            return e
        }
        func indented(_ indent: String) -> String {
            element.split(separator: "\n", omittingEmptySubsequences: false).map { indent + $0 }.joined(separator: "\n")
        }
        let before = text.substring(with: NSRange(location: linesStart, length: pos - linesStart))

        if before.allSatisfy({ $0 == " " || $0 == "\t" }) && pos < linesEnd {
            // At the line start: insert before the line, with its indentation.
            let new = indented(indent(from: linesStart))
            let result = text.replacingCharacters(in: NSRange(location: linesStart, length: 0), with: new + "\n")
            return Result(html: result, cursor: linesStart + (new as NSString).length)
        }
        // Otherwise after the line, indented like it or like the following line if that one is deeper.
        let here = indent(from: linesStart)
        let following = linesEnd < length ? indent(from: linesEnd + 1) : ""
        let new = "\n" + indented(following.count > here.count ? following : here)
        let result = text.replacingCharacters(in: NSRange(location: linesEnd, length: 0), with: new)
        return Result(html: result, cursor: linesEnd + (new as NSString).length)
    }
}
