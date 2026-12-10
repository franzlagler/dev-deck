import Foundation

/// Indents HTML according to its nesting – nothing more (ADR 0036): lines are neither wrapped nor joined,
/// nothing is added or repaired. Only the whitespace at the line start changes, two spaces per level.
/// In `<pre>`, `<style>`, `<script>`, `<textarea>`, in comments and in tags spanning several lines everything stays as it is.
public enum HTMLFormat {
    private static let empty: Set<String> = ["area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta",
                                             "source", "track", "wbr"]
    private static let raw: Set<String> = ["pre", "style", "script", "textarea"]

    private struct State {
        var stack: [String] = []
        var rawElement: String?
        var inComment = false
        /// A tag that began in an earlier line and is not yet closed.
        var openTag: (name: String, closing: Bool, initialQuote: Character?)?
    }

    public static func indent(_ html: String) -> String {
        var z = State()
        var result: [String] = []
        for line in html.split(separator: "\n", omittingEmptySubsequences: false) {
            var character = Array(line)
            // Lines in the middle of a comment, tag or raw text remain unchanged.
            let immutable = z.inComment || z.openTag != nil
                || (z.rawElement != nil && !startsWithClosingTag(character, name: z.rawElement!))
            if immutable {
                scan(character, from: 0, &z)
                result.append(String(line))
                continue
            }
            z.rawElement = nil
            let start = character.firstIndex { $0 != " " && $0 != "\t" } ?? character.count
            character = Array(character[start...])
            if character.isEmpty { result.append(""); continue }
            let next = leadingTags(character, &z)
            result.append(String(repeating: "  ", count: z.stack.count) + String(character))
            scan(character, from: next, &z)
        }
        return result.joined(separator: "\n")
    }

    private static func startsWithClosingTag(_ character: [Character], name: String) -> Bool {
        let text = String(character.drop { $0 == " " || $0 == "\t" }).lowercased()
        return text.hasPrefix("</\(name)")
    }

    /// Closing tags at the line start (and a `<li>` after an open `<li>`) already affect the indentation of the line.
    /// Returns the position after the processed closing tags.
    private static func leadingTags(_ character: [Character], _ z: inout State) -> Int {
        var i = 0
        while let tag = tag(in: character, at: i), tag.closing {
            close(tag.name, &z.stack)
            i = tag.end
        }
        if let tag = tag(in: character, at: i), !tag.closing { closeAutomatically(before: tag.name, &z.stack) }
        return i
    }

    private struct Tag { let name: String; let closing: Bool; let end: Int }

    /// A complete tag that begins at position `i` and ends in this line.
    private static func tag(in character: [Character], at i: Int) -> Tag? {
        guard i < character.count, character[i] == "<" else { return nil }
        var j = i + 1
        let closing = j < character.count && character[j] == "/"
        if closing { j += 1 }
        let start = j
        while j < character.count, character[j].isLetter || character[j].isNumber || character[j] == "-" || character[j] == ":" { j += 1 }
        guard j > start, character[start].isLetter else { return nil }
        let name = String(character[start..<j]).lowercased()
        guard let end = tagEnd(character, from: j, quote: nil) else { return nil }
        return Tag(name: name, closing: closing, end: end.position + 1)
    }

    /// Position of `>` that ends the tag (respecting quotes); `nil` if the line ends before.
    private static func tagEnd(_ character: [Character], from i: Int, quote: Character?) -> (position: Int, selfClosing: Bool)? {
        var quote = quote
        var j = i
        while j < character.count {
            let c = character[j]
            if let a = quote { if c == a { quote = nil } }
            else if c == "\"" || c == "'" { quote = c }
            else if c == ">" { return (j, j > 0 && character[j - 1] == "/") }
            j += 1
        }
        return nil
    }

    private static func close(_ name: String, _ stack: inout [String]) {
        guard let index = stack.lastIndex(of: name) else { return }
        stack.removeSubrange(index...)
    }

    /// `<li>` closes an open `<li>` etc., even without a closing tag.
    private static func closeAutomatically(before name: String, _ stack: inout [String]) {
        let groups: [String: Set<String>] = ["li": ["li"], "dt": ["dt", "dd"], "dd": ["dt", "dd"],
                                              "td": ["td", "th"], "th": ["td", "th"], "tr": ["td", "th", "tr"], "option": ["option"]]
        guard let to = groups[name] else { return }
        while let last = stack.last, to.contains(last) { stack.removeLast() }
    }

    /// Reads a line from `ab` and updates stack, comment, raw and tag state.
    private static func scan(_ character: [Character], from start: Int, _ z: inout State) {
        var i = start
        // Finish reading a tag from an earlier line.
        if let open = z.openTag {
            guard let end = tagEnd(character, from: 0, quote: open.initialQuote) else { return }
            z.openTag = nil
            turn(Tag(name: open.name, closing: open.closing, end: end.position + 1),
                  selfClosing: end.selfClosing, &z)
            i = end.position + 1
        }
        while i < character.count {
            if z.inComment {
                guard let end = find("-->", in: character, from: i) else { return }
                z.inComment = false
                i = end + 3
                continue
            }
            if let raw = z.rawElement {
                guard let end = find("</\(raw)", in: character, from: i) else { return }
                i = end
                z.rawElement = nil
            }
            guard let lt = character[i...].firstIndex(of: "<") else { return }
            i = lt
            if find("<!--", in: character, from: i) == i { z.inComment = true; i += 4; continue }
            if i + 1 < character.count, character[i + 1] == "!" || character[i + 1] == "?" {
                guard let end = tagEnd(character, from: i + 1, quote: nil) else { return }
                i = end.position + 1
                continue
            }
            var j = i + 1
            let closing = j < character.count && character[j] == "/"
            if closing { j += 1 }
            let start = j
            while j < character.count, character[j].isLetter || character[j].isNumber || character[j] == "-" || character[j] == ":" { j += 1 }
            guard j > start, character[start].isLetter else { i += 1; continue }
            let name = String(character[start..<j]).lowercased()
            if let end = tagEnd(character, from: j, quote: nil) {
                turn(Tag(name: name, closing: closing, end: end.position + 1), selfClosing: end.selfClosing, &z)
                i = end.position + 1
            } else {
                z.openTag = (name, closing, openQuote(character, from: j))
                return
            }
        }
    }

    /// The quote that is still open at the line end.
    private static func openQuote(_ character: [Character], from i: Int) -> Character? {
        var a: Character?
        for c in character[i...] { if let x = a { if c == x { a = nil } } else if c == "\"" || c == "'" { a = c } }
        return a
    }

    private static func turn(_ tag: Tag, selfClosing: Bool, _ z: inout State) {
        if tag.closing { close(tag.name, &z.stack); return }
        if empty.contains(tag.name) || selfClosing { return }
        closeAutomatically(before: tag.name, &z.stack)
        z.stack.append(tag.name)
        if raw.contains(tag.name) { z.rawElement = tag.name }
    }

    private static func find(_ pattern: String, in character: [Character], from i: Int) -> Int? {
        let m = Array(pattern.lowercased())
        guard !m.isEmpty, character.count >= m.count else { return nil }
        var j = i
        while j + m.count <= character.count {
            if (0..<m.count).allSatisfy({ Character(String(character[j + $0]).lowercased()) == m[$0] }) { return j }
            j += 1
        }
        return nil
    }
}
