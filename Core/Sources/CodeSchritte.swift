import Foundation

/// Steps of code highlighting: `data-steps="2 | 3-5 | 7, 9"` on a `<code>`.
/// `|` separates steps, `-` denotes ranges, `,` several lines in one step. Lines count from 1.
public enum CodeSteps {
    public struct Failure: Error, Equatable {
        public let message: String
    }

    /// One step of a slide: which code block (index among all `<code>` of the slide) and which lines.
    public struct Step: Equatable, Sendable {
        public let block: Int
        public let lines: [Int]
    }

    // MARK: Reading and writing the specification

    public static func read(_ specification: String) throws -> [[Int]] {
        let cleaned = specification.trimmingCharacters(in: .whitespaces)
        guard !cleaned.isEmpty else { return [] }
        return try cleaned.split(separator: "|", omittingEmptySubsequences: false).map { part in
            let part = part.trimmingCharacters(in: .whitespaces)
            guard !part.isEmpty else { throw Failure(message: L("Leerer Schritt in „\(specification)“.")) }
            var lines = Set<Int>()
            for piece in part.split(separator: ",") {
                let piece = piece.trimmingCharacters(in: .whitespaces)
                let bounds = piece.split(separator: "-").map { Int($0.trimmingCharacters(in: .whitespaces)) }
                switch bounds.count {
                case 1:
                    guard let z = bounds[0], z >= 1 else { throw Failure(message: L("„\(piece)“ ist keine Zeilennummer.")) }
                    lines.insert(z)
                case 2:
                    guard let of = bounds[0], let to = bounds[1], of >= 1, of <= to else {
                        throw Failure(message: L("„\(piece)“ ist kein gültiger Zeilenbereich."))
                    }
                    lines.formUnion(of...to)
                default:
                    throw Failure(message: L("„\(piece)“ ist keine gültige Angabe."))
                }
            }
            return lines.sorted()
        }
    }

    public static func specification(_ steps: [[Int]]) -> String {
        steps.map { groups($0).map { $0.count == 1 ? "\($0[0])" : "\($0.first!)-\($0.last!)" }.joined(separator: ", ") }
            .joined(separator: " | ")
    }

    /// Text for screen readers, e.g. „Zeilen 3 bis 5“.
    public static func description(_ lines: [Int], language: String = "de") -> String {
        DeckTexts(language: language).lines(groups(lines), count: lines.count)
    }

    /// Merges consecutive lines: [1,2,3,5] → [[1,2,3],[5]].
    static func groups(_ lines: [Int]) -> [[Int]] {
        var result: [[Int]] = []
        for z in lines.sorted() {
            if let last = result.last?.last, z == last + 1 { result[result.count - 1].append(z) }
            else { result.append([z]) }
        }
        return result
    }

    // MARK: Steps of a slide

    /// All steps of a slide in order, across all code blocks.
    public static func steps(in slide: Slide) -> [Step] {
        HTMLFragment(slide.html).elements("code").enumerated().flatMap { index, code -> [Step] in
            guard let specification = code.attribute("data-steps"), let list = try? read(specification) else { return [] }
            return list.map { Step(block: index, lines: $0) }
        }
    }

    /// Errors in step specifications of a slide. Not a Befund: they do not violate any rule of the Regelwerk.
    public static func error(in slide: Slide) -> [StepError] {
        var number = 0
        return HTMLFragment(slide.html).elements("code").compactMap { code -> StepError? in
            guard let specification = code.attribute("data-steps") else { return nil }
            number += 1
            let linesCount = code.text.components(separatedBy: "\n").count
            do {
                let toHigh = try read(specification).flatMap { $0 }.filter { $0 > linesCount }
                guard let first = toHigh.min() else { return nil }
                return StepError(slideID: slide.id,
                    message: "Code-Block \(number): Zeile \(first) gibt es nicht, der Code hat \(linesCount) Zeile\(linesCount == 1 ? "" : "n").")
            } catch {
                return StepError(slideID: slide.id,
                    message: L("Code-Block \(String(number)): „\(specification)“ ist keine gültige Schrittangabe. Beispiel: 2 | 3-5 | 7, 9"))
            }
        }
    }
}

/// An error in the step specification of a code block. Not a Befund because it violates no rule.
public struct StepError: Equatable, Sendable {
    public let slideID: Slide.ID
    public let message: String
}

// MARK: - Line-by-line rendering

extension CodeBlock {
    /// Splits colored HTML into lines; open spans are closed at the end of the line and reopened.
    static func lines(fromHTML html: String) -> [String] {
        var lines: [String] = []
        var current = ""
        var open: [String] = []
        var rest = Substring(html)
        while !rest.isEmpty {
            if rest.hasPrefix("<") {
                let end = rest.firstIndex(of: ">").map { rest.index(after: $0) } ?? rest.endIndex
                let tag = String(rest[..<end])
                if tag.hasPrefix("</") { if !open.isEmpty { open.removeLast() } }
                else if !tag.hasSuffix("/>") { open.append(tag) }
                current += tag
                rest = rest[end...]
            } else if rest.first == "\n" {
                current += String(repeating: "</span>", count: open.count)
                lines.append(current)
                current = open.joined()
                rest = rest.dropFirst()
            } else {
                let end = rest.firstIndex { $0 == "<" || $0 == "\n" } ?? rest.endIndex
                current += rest[..<end]
                rest = rest[end...]
            }
        }
        lines.append(current)
        return lines
    }

    /// Wraps each line in `<span class="line">`, highlighted ones with an additional class.
    static func withLines(_ html: String, highlighted: Set<Int>, diff: Bool = false) -> String {
        lines(fromHTML: html).enumerated().map { index, line in
            var className = highlighted.contains(index + 1) ? "line highlighted" : "line"
            if diff {
                // First character of the text (without tags): „+“ added, „-“ removed. The characters stay in the text.
                let text = line.replacing(/<[^>]*>/, with: "")
                if text.hasPrefix("+") && !text.hasPrefix("+++") { className += " diff-added" }
                else if text.hasPrefix("-") && !text.hasPrefix("---") { className += " diff-removed" }
            }
            return #"<span class="\#(className)">\#(line)</span>"#
        }.joined()
    }
}
