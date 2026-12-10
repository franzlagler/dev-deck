import Foundation

/// Converts speaker notes (simple Markdown) to HTML: paragraphs, line breaks, lists, bold, italic.
/// There is no code in notes; backticks stay text.
/// Everything else is escaped; custom HTML in notes appears as text.
public enum NotesHTML {
    public static func html(_ notes: String) -> String {
        let text = notes.replacingOccurrences(of: "\r\n", with: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "" }
        return text.split(separator: /\n[ \t]*\n/).map { block(String($0)) }.joined(separator: "\n")
    }

    private static func block(_ block: String) -> String {
        let raw = block.split(separator: "\n").map(String.init)
        let points = raw.compactMap(listItem)
        if !points.isEmpty, points.count == raw.count {
            var i = 0
            return list(points, &i, layer: points[0].layer)
        }
        let lines = raw.map { $0.trimmingCharacters(in: .whitespaces) }
        return "<p>" + lines.map(inline).joined(separator: "<br>") + "</p>"
    }

    /// A list item: level (two spaces per level), numbered or not, content.
    struct Point { let layer: Int; let numbered: Bool; let content: String }

    static func listItem(_ line: String) -> Point? {
        guard let t = line.firstMatch(of: /^( *)(?:[-*]|(\d+)\.)\s(.*)$/) else { return nil }
        return Point(layer: t.1.count / 2, numbered: t.2 != nil, content: String(t.3))
    }

    /// List from `i`; deeper items become the sublist of the previous item.
    private static func list(_ points: [Point], _ i: inout Int, layer: Int) -> String {
        let tag = points[i].numbered ? "ol" : "ul"
        var html = "<\(tag)>"
        while i < points.count, points[i].layer >= layer {
            html += "<li>" + inline(points[i].content)
            i += 1
            if i < points.count, points[i].layer > layer {
                html += list(points, &i, layer: points[i].layer)
            }
            html += "</li>"
        }
        return html + "</\(tag)>"
    }

    private static func inline(_ text: String) -> String {
        CodeBlock.masked(text)
            .replacing(/\*\*([^*]+)\*\*/) { "<strong>\($0.1)</strong>" }
            .replacing(/\*([^*]+)\*/) { "<em>\($0.1)</em>" }
    }
}
