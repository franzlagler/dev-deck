import Foundation

/// Building blocks: graphical rendering of lists via classes (`flow-horizontal`, `flow-vertical`, `group-horizontal`,
/// `group-vertical`, `hierarchy`, `box`); `<mark>` around the whole text of an entry highlights the box (ADR 0024).
/// The slide stays an ordinary list; the scaffold prepares it for display.
public enum BuildingBlocks {

    /// Prepares the HTML of a slide for display:
    /// - Hierarchies: the text of each entry (before a sublist) is wrapped in `<span class="node">`.
    /// - Entries whose whole text (before a sublist) is inside `<mark>` get `data-highlight`: the scaffold
    ///   then colors the whole box. A `<mark>` in the middle of the text only marks that spot – CSS alone cannot tell the difference.
    /// - All lists get `role="list"`: the scaffold draws their bullets itself (`list-style: none`),
    ///   and WebKit otherwise does not announce lists without built-in markers as lists.
    /// - Callouts (`callout-info` …) get the icon of their variant at the front, with the label in the language of the
    ///   deck as `aria-label` (ADR 0026).
    static func prepare(_ html: String, language: String = "de", radius: Double = 12, donutGap: Double = 8) -> String {
        var result = html
        if result.contains("chart-") { result = Charts.prepare(result, language: language, radius: radius, gap: donutGap) }
        if result.contains("callout-") { result = withCalloutSymbol(result, language: language) }
        if result.contains("hierarchy") { result = prepareHierarchies(result) }
        if result.contains("<mark") { result = markHighlightedEntries(result) }
        return addListRole(result)
    }

    // MARK: Callout icon

    private static func withCalloutSymbol(_ html: String, language: String) -> String {
        html.replacing(/<([a-zA-Z][a-zA-Z0-9]*)(\s[^<>]*?\bclass=(["'])(?:[^"']*\s)?callout-(info|success|warning|error)(?:\s[^"']*)?\3[^<>]*)>(?!<span class="callout-symbol")/) { hits in
            guard let variant = CalloutVariant(rawValue: String(hits.4)) else { return String(hits.0) }
            let name = variant.label(language: language)
            return String(hits.0) + #"<span class="callout-symbol" role="img" aria-label="\#(name)"></span>"#
        }
    }

    // MARK: Highlighted entries

    private static func markHighlightedEntries(_ html: String) -> String {
        html.replacing(/<li\b([^<>]*)>(\s*(?:<span class="node">)?\s*<mark\b[^<>]*>(?:(?!<\/?mark\b).)*<\/mark>\s*(?:<\/span>)?\s*)(?=<ul\b|<ol\b|<\/li>)/.dotMatchesNewlines()) { hits in
            hits.1.contains("data-highlight") ? String(hits.0) : "<li\(hits.1) data-highlight>\(hits.2)"
        }
    }

    // MARK: List role

    private static func addListRole(_ html: String) -> String {
        html.replacing(/<(ol|ul)\b([^>]*)>/) { hits in
            let attribute = String(hits.2)
            guard !attribute.contains("role=") else { return String(hits.0) }
            return "<\(hits.1)\(attribute) role=\"list\">"
        }
    }

    // MARK: Hierarchy

    private static func prepareHierarchies(_ html: String) -> String {
        var result = html
        // Replace from back to front so that earlier positions stay valid.
        for range in hierarchyRanges(in: html).reversed() {
            let start = String.Index(utf16Offset: range.lowerBound, in: html)
            let end = String.Index(utf16Offset: range.upperBound, in: html)
            let original = String(html[start..<end])
            guard let root = HTMLFragment(original).root.children("ul").first ?? HTMLFragment(original).root.children("ol").first
            else { continue }
            let opening = String(original[..<(original.firstIndex(of: ">").map { original.index(after: $0) } ?? original.endIndex)])
            let closing = "</\(root.name)>"
            var new = opening
            for kind in root.childrenNode { new += serialize(kind, inHierarchy: true) }
            new += closing
            result.replaceSubrange(
                String.Index(utf16Offset: range.lowerBound, in: result)..<String.Index(utf16Offset: range.upperBound, in: result),
                with: new)
        }
        return result
    }

    /// UTF-16 ranges of all outermost `<ul|ol class="…hierarchy…">…</ul|ol>`.
    private static func hierarchyRanges(in html: String) -> [Range<Int>] {
        var ranges: [Range<Int>] = []
        let tags = html.matches(of: /<(\/?)(ul|ol)\b([^>]*)>/)
        var depth = 0
        var start: Int?
        for tag in tags {
            let position = tag.range.lowerBound.utf16Offset(in: html)
            if tag.1.isEmpty {
                if start == nil, tag.3.contains("hierarchy"),
                   String(tag.3).firstMatch(of: /\bclass="[^"]*\bhierarchy\b[^"]*"/) != nil {
                    start = position
                    depth = 0
                }
                if start != nil { depth += 1 }
            } else if let s = start {
                depth -= 1
                if depth == 0 {
                    ranges.append(s..<tag.range.upperBound.utf16Offset(in: html))
                    start = nil
                }
            }
        }
        return ranges
    }

    private static let emptyElements: Set<String> = ["area", "base", "br", "col", "embed", "hr", "img", "input",
                                                      "link", "meta", "source", "track", "wbr"]
    private static let rawTextElements: Set<String> = ["style", "script", "textarea"]

    /// Writes a node back as HTML; inside a hierarchy with node boxes and list role.
    private static func serialize(_ node: HTMLNode, inHierarchy: Bool, raw: Bool = false) -> String {
        switch node {
        case .text(let t):
            return raw ? t : CodeBlock.masked(t)
        case .element(let e):
            var attribute = e.attribute
            let isList = e.name == "ul" || e.name == "ol"
            if inHierarchy, isList, attribute["role"] == nil { attribute["role"] = "list" }
            let header = "<\(e.name)" + attribute.keys.sorted().map { " \($0)=\"\(maskedAttribute(attribute[$0]!))\"" }.joined() + ">"
            if emptyElements.contains(e.name) { return header }
            let isRaw = rawTextElements.contains(e.name)

            var content = ""
            if inHierarchy, e.name == "li" {
                // Text before the first sublist becomes the node box.
                let limit = e.childrenNode.firstIndex { k in
                    if case .element(let kind) = k { return kind.name == "ul" || kind.name == "ol" } else { return false }
                } ?? e.childrenNode.count
                let front = e.childrenNode[..<limit].map { serialize($0, inHierarchy: true) }.joined()
                if !front.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    content += #"<span class="node">"# + front + "</span>"
                }
                content += e.childrenNode[limit...].map { serialize($0, inHierarchy: true) }.joined()
            } else {
                content = e.childrenNode.map { serialize($0, inHierarchy: inHierarchy, raw: isRaw) }.joined()
            }
            return header + content + "</\(e.name)>"
        }
    }

    private static func maskedAttribute(_ value: String) -> String {
        value.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "\"", with: "&quot;")
    }
}
