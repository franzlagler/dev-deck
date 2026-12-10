import Foundation

/// Markdown of the speaker notes: emphasis, stage directions and the conversion into formatted lines.
/// There is no code in notes – backticks remain ordinary characters.
/// Same rules as `NotizenHTML` – what appears bold here becomes `<strong>` in presenter view and export.
/// Positions in UTF-16 like `NSTextView`.
public enum NotesMarkdown {
    public enum Kind: String, Sendable { case bold, italic, character, direction }

    public struct Highlighting: Equatable, Sendable {
        public let kind: Kind
        public let range: NSRange
    }

    // MARK: Emphasis

    public static func highlights(in text: String) -> [Highlighting] {
        // Found items are masked in a copy so that e.g. asterisks in code or in bold do not count again.
        let mask = NSMutableString(string: text)
        var result: [Highlighting] = []

        func escape(_ r: NSRange) {
            mask.replaceCharacters(in: r, with: String(repeating: "\u{1}", count: r.length))
        }

        // List markers at the line start.
        for hits in find(#"(?m)^[ \t]*((?:[-*]|\d+\.) )"#, in: mask as String) {
            let r = hits.range(at: 1)
            result.append(.init(kind: .character, range: r))
            escape(r)
        }
        // Stage directions like [Pause]; a Markdown link [Text](Adresse) does not belong to them.
        for hits in find(Self.directionPattern, in: mask as String) {
            result.append(.init(kind: .direction, range: hits.range))
            escape(hits.range)
        }
        emphasize(#"\*\*([^*\n]+)\*\*"#, .bold, 2)
        emphasize(#"\*([^*\n]+)\*"#, .italic, 1)
        return result.sorted { $0.range.location < $1.range.location }

        func emphasize(_ pattern: String, _ kind: Kind, _ characterLength: Int) {
            for hits in find(pattern, in: mask as String) {
                let fully = hits.range, inside = hits.range(at: 1)
                result.append(.init(kind: .character, range: NSRange(location: fully.location, length: characterLength)))
                result.append(.init(kind: kind, range: inside))
                result.append(.init(kind: .character, range: NSRange(location: NSMaxRange(inside), length: characterLength)))
                escape(fully)
            }
        }
    }

    static let directionPattern = #"\[[^\[\]\n]{1,30}\](?!\()"#

    public struct StageDirection: Equatable, Sendable {
        public let text: String
        public let range: NSRange
    }

    /// Stage directions of the notes, e.g. for the presenter view.
    public static func stageDirections(in text: String) -> [StageDirection] {
        highlights(in: text).filter { $0.kind == .direction }
            .map { StageDirection(text: (text as NSString).substring(with: $0.range), range: $0.range) }
    }

    private static func find(_ pattern: String, in text: String) -> [NSTextCheckingResult] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        return regex.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    }

    // MARK: Lines with runs (Keynote-style notes field)

    /// List item of a line: level (two spaces per level in Markdown) and whether numbered.
    public struct ListItem: Equatable, Sendable {
        public var layer: Int
        public var numbered: Bool
        public init(layer: Int, numbered: Bool) {
            self.layer = layer
            self.numbered = numbered
        }
    }

    /// A piece of text with uniform formatting.
    public struct Run: Equatable, Sendable {
        public var text: String
        public var bold: Bool
        public var italic: Bool
        public init(text: String, bold: Bool = false, italic: Bool = false) {
            self.text = text
            self.bold = bold
            self.italic = italic
        }
    }

    /// A line of the notes: optionally a list item, then formatted runs. Stage directions remain text.
    public struct Line: Equatable, Sendable {
        public var list: ListItem?
        public var runs: [Run]
        public init(list: ListItem?, runs: [Run]) {
            self.list = list
            self.runs = runs
        }
    }

    /// Markdown → lines, by the same rules as `NotizenHTML`.
    public static func lines(from markdown: String) -> [Line] {
        markdown.components(separatedBy: "\n").map { line in
            guard let t = line.firstMatch(of: #/^( *)(?:[-*]|(\d+)\.) /#) else {
                return Line(list: nil, runs: runs(from: line))
            }
            return Line(list: ListItem(layer: t.1.count / 2, numbered: t.2 != nil),
                         runs: runs(from: String(line[t.range.upperBound...])))
        }
    }

    private static func runs(from text: String) -> [Run] {
        var result: [Run] = []
        var rest = Substring(text)
        func plain(_ s: Substring) { if !s.isEmpty { result.append(Run(text: String(s))) } }
        while let t = rest.firstMatch(of: /\*\*\*([^*\n]+)\*\*\*|\*\*([^*\n]+)\*\*|\*([^*\n]+)\*/) {
            plain(rest[rest.startIndex..<t.range.lowerBound])
            if let both = t.1 { result.append(Run(text: String(both), bold: true, italic: true)) }
            else if let bold = t.2 { result.append(Run(text: String(bold), bold: true)) }
            else if let italic = t.3 { result.append(Run(text: String(italic), italic: true)) }
            rest = rest[t.range.upperBound...]
        }
        plain(rest)
        return result
    }

    /// Lines → Markdown. Numbers are renumbered consecutively, equal adjacent runs merge.
    public static func markdown(from lines: [Line]) -> String {
        var counter: [Int: Int] = [:]
        return lines.map { line -> String in
            var start = ""
            if let point = line.list {
                counter = counter.filter { $0.key <= point.layer }
                let indent = String(repeating: " ", count: 2 * point.layer)
                if point.numbered {
                    counter[point.layer, default: 0] += 1
                    start = indent + "\(counter[point.layer]!). "
                } else {
                    counter[point.layer] = nil
                    start = indent + "- "
                }
            } else {
                counter = [:]
            }
            return start + merged(line.runs).map { run in
                let character = run.bold && run.italic ? "***" : run.bold ? "**" : run.italic ? "*" : ""
                return character + run.text + character
            }.joined()
        }.joined(separator: "\n")
    }

    private static func merged(_ runs: [Run]) -> [Run] {
        var result: [Run] = []
        for run in runs where !run.text.isEmpty {
            if var last = result.last, last.bold == run.bold, last.italic == run.italic {
                last.text += run.text
                result[result.count - 1] = last
            } else {
                result.append(run)
            }
        }
        return result
    }
}
