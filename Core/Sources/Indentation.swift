import Foundation

/// Indentation in the HTML editor: two spaces per level, as in the rest of the HTML of the slides.
/// Pure text logic on UTF-16 positions (like `NSTextView`); the editor applies the edit,
/// so that undo and VoiceOver stay those of the system.
public enum Indentation {
    public static let unit = "  "

    /// Replace `range` with `replacement` and then set the selection to `selection`.
    public struct Editing: Equatable, Sendable {
        public var range: NSRange
        public var replacement: String
        public var selection: NSRange

        public init(range: NSRange, replacement: String, selection: NSRange) {
            self.range = range
            self.replacement = replacement
            self.selection = selection
        }
    }

    // MARK: Line break

    /// Return only inserts a line break (and replaces the selection). The indentation of the line is not carried over and after an
    /// opening tag there is no level any more: indent with Tab or the “Indent HTML” button.
    public static func lineBreak(in text: String, selection: NSRange) -> Editing {
        insert("\n", insteadOf: selection)
    }

    // MARK: Tab and Shift-Tab

    /// Tab: without a selection one level at the cursor; with a selection all touched lines are indented
    /// (a selection is never replaced by spaces). `nil` if the selection touches only empty lines.
    public static func indent(in text: String, selection: NSRange) -> Editing? {
        guard selection.length > 0 else { return insert(unit, insteadOf: selection) }
        return lineByLine(text, selection) { line in
            line.isEmpty ? (line, 0) : (unit + line, -(unit as NSString).length)
        }
    }

    /// Shift-Tab: the touched lines lose one level (up to two spaces or one tab).
    /// `nil` if no line is indented.
    public static func outdent(in text: String, selection: NSRange) -> Editing? {
        lineByLine(text, selection) { line in
            let out = line.hasPrefix("\t") ? 1 : line.prefix(2).prefix { $0 == " " }.count
            return (String(line.dropFirst(out)), out)
        }
    }

    // MARK: Input

    /// Typing `/` directly after `<` at the start of a line: the closing tag moves out one level.
    public static func input(_ character: String, in text: String, selection: NSRange) -> Editing? {
        guard character == "/", selection.length == 0 else { return nil }
        let s = text as NSString
        let line = lineStart(s, selection.location)
        let before = s.substring(with: NSRange(location: line, length: selection.location - line))
        let indent = before.dropLast()
        guard before.hasSuffix("<"), !indent.isEmpty, indent.allSatisfy({ $0 == " " || $0 == "\t" }),
              !inCodeBlock(s, selection.location) else { return nil }
        let out = indent.hasPrefix("\t") ? 1 : min(2, indent.prefix { $0 == " " }.count)
        let replacement = String(indent.dropFirst(out)) + "</"
        return Editing(range: NSRange(location: line, length: selection.location - line), replacement: replacement,
                           selection: NSRange(location: line + (replacement as NSString).length, length: 0))
    }

    // MARK: Helpers

    private static func insert(_ replacement: String, insteadOf selection: NSRange) -> Editing {
        Editing(range: selection, replacement: replacement,
                    selection: NSRange(location: selection.location + (replacement as NSString).length, length: 0))
    }

    private static func lineStart(_ s: NSString, _ place: Int) -> Int {
        s.lineRange(for: NSRange(location: place, length: 0)).location
    }

    /// Is the position inside a `<pre>` whose whitespace belongs to the content?
    private static func inCodeBlock(_ s: NSString, _ place: Int) -> Bool {
        let before = s.substring(to: place).lowercased() as NSString
        let on = before.range(of: "<pre", options: .backwards).location
        guard on != NSNotFound else { return false }
        let to = before.range(of: "</pre>", options: .backwards).location
        return to == NSNotFound || to < on
    }

    /// Applies `aendere` to every line the selection touches. `aendere` returns the new line and
    /// how many characters at the start of the line are removed (negative: added). A line at whose start the
    /// selection merely ends does not count. `nil` if nothing changes.
    private static func lineByLine(_ text: String, _ selection: NSRange,
                                    _ change: (String) -> (String, Int)) -> Editing? {
        let s = text as NSString
        var end = NSMaxRange(selection)
        if selection.length > 0, lineStart(s, end) == end { end -= 1 }
        let block = s.lineRange(for: NSRange(location: selection.location, length: end - selection.location))
        let blockText = s.substring(with: block)

        var lines = blockText.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if blockText.hasSuffix("\n") { lines.removeLast() }

        // For each line: start in the old text and change at the line start.
        var changes: [(start: Int, out: Int)] = []
        var newLines: [String] = []
        var place = block.location
        for line in lines {
            let (new, out) = change(line)
            changes.append((place, out))
            newLines.append(new)
            place += (line as NSString).length + 1
        }
        guard changes.contains(where: { $0.out != 0 }) else { return nil }

        /// New position of an old one: lines that begin before it shift it; if it falls into the
        /// removed indentation of its line, it moves to the line start.
        func newPosition(_ p: Int) -> Int {
            var shift = 0
            for a in changes where a.start < p {
                shift -= a.out > 0 ? min(a.out, p - a.start) : a.out
            }
            return p + shift
        }
        let start = newPosition(selection.location)
        let finish = newPosition(NSMaxRange(selection))
        let replacement = newLines.joined(separator: "\n") + (blockText.hasSuffix("\n") ? "\n" : "")
        return Editing(range: block, replacement: replacement, selection: NSRange(location: start, length: finish - start))
    }
}
