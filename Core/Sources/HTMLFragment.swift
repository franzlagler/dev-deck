/// An element of the parsed slide fragment.
final class HTMLElement {
    let name: String
    let attribute: [String: String]
    var childrenNode: [HTMLNode] = []

    init(name: String, attribute: [String: String]) {
        self.name = name
        self.attribute = attribute
    }

    func attribute(_ name: String) -> String? {
        attribute[name.lowercased()]
    }

    /// Direct child elements with the given tag name.
    func children(_ tag: String) -> [HTMLElement] {
        childrenNode.compactMap {
            if case .element(let e) = $0, e.name == tag.lowercased() { e } else { nil }
        }
    }

    /// All descendants in document order.
    var allDescendants: [HTMLElement] {
        childrenNode.flatMap { node -> [HTMLElement] in
            if case .element(let e) = node { [e] + e.allDescendants } else { [] }
        }
    }

    /// Descendants with the given tag name in document order.
    func descendants(_ tag: String) -> [HTMLElement] {
        allDescendants.filter { $0.name == tag.lowercased() }
    }

    /// All contained text.
    var text: String {
        childrenNode.map {
            switch $0 {
            case .text(let t): t
            case .element(let e): e.text
            }
        }.joined()
    }

    /// Contained text with collapsed whitespace.
    var normalizedText: String { text.normalized }

    /// Whether the element is explicitly marked as decorative or invisible to assistive technologies.
    var isExplicitlyDecorative: Bool {
        let role = attribute("role")?.lowercased()
        return role == "presentation" || role == "none" || attribute("aria-hidden")?.lowercased() == "true"
    }
}

enum HTMLNode {
    case element(HTMLElement)
    case text(String)
}

/// A parsed slide fragment.
///
/// Deliberately a tolerant parser of its own: the HTML mode of `XMLDocument` discards, among other things, `<svg>`
/// entirely, which would make rules check nothing. WebKit is taboo in the Core (ADR 0004).
struct HTMLFragment {
    let root: HTMLElement

    init(_ html: String) {
        root = HTMLParser(html).parse()
    }

    var allElements: [HTMLElement] { root.allDescendants }

    func elements(_ tag: String) -> [HTMLElement] {
        root.descendants(tag)
    }
}

extension String {
    /// Collapsed whitespace, without edges.
    var normalized: String {
        split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

/// Decodes HTML entities (`&lt;`, `&amp;`, `&#65;` …) in a text.
func htmlDecoded(_ text: String) -> String {
    HTMLParser.decode(text)
}

// MARK: - Parser

private final class HTMLParser {
    private static let emptyElements: Set<String> = [
        "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr",
    ]
    private static let rawTextElements: Set<String> = ["style", "script", "textarea"]

    private let character: [Character]
    private var pos = 0
    private var stack: [HTMLElement]

    init(_ html: String) {
        character = Array(html)
        stack = [HTMLElement(name: "#fragment", attribute: [:])]
    }

    func parse() -> HTMLElement {
        var text = ""
        while pos < character.count {
            if character[pos] == "<", let end = attemptsTag() {
                addTextAdd(&text)
                end()
            } else {
                text.append(character[pos])
                pos += 1
            }
        }
        addTextAdd(&text)
        return stack[0]
    }

    private func addTextAdd(_ text: inout String) {
        guard !text.isEmpty else { return }
        stack.last!.childrenNode.append(.text(Self.decode(text)))
        text = ""
    }

    /// Reads a tag, comment or declaration at `pos`.
    /// Returns `nil` if no tag begins there (the `<` is then text).
    private func attemptsTag() -> (() -> Void)? {
        let start = pos
        if startsWith("<!--") {
            pos = find("-->").map { $0 + 3 } ?? character.count
            return {}
        }
        if startsWith("<!") || startsWith("<?") {
            pos = find(">").map { $0 + 1 } ?? character.count
            return {}
        }
        pos += 1
        let isEndTag = pos < character.count && character[pos] == "/"
        if isEndTag { pos += 1 }
        guard pos < character.count, character[pos].isLetter else {
            pos = start
            return nil
        }
        let name = readName().lowercased()

        if isEndTag {
            pos = find(">").map { $0 + 1 } ?? character.count
            return { [self] in close(name) }
        }

        let (attribute, selfClosing) = readAttribute()
        let element = HTMLElement(name: name, attribute: attribute)

        if Self.rawTextElements.contains(name) && !selfClosing {
            let contentStart = pos
            let contentEnd = findWithoutUpperLowercase("</\(name)") ?? character.count
            let content = String(character[contentStart..<contentEnd])
            element.childrenNode.append(.text(content))
            pos = contentEnd
            if pos < character.count { pos = find(">").map { $0 + 1 } ?? character.count }
            return { [self] in stack.last!.childrenNode.append(.element(element)) }
        }

        return { [self] in
            stack.last!.childrenNode.append(.element(element))
            if !selfClosing && !Self.emptyElements.contains(name) {
                open(element)
            }
        }
    }

    private func open(_ element: HTMLElement) {
        stack.append(element)
    }

    /// Closes the most recently opened element with this name, along with everything still open inside it.
    /// Unmatched end tags are ignored.
    private func close(_ name: String) {
        guard let index = stack.lastIndex(where: { $0.name == name }), index > 0 else { return }
        stack.removeSubrange(index...)
    }

    private func readName() -> String {
        var name = ""
        while pos < character.count, character[pos].isLetter || character[pos].isNumber || "-:_.".contains(character[pos]) {
            name.append(character[pos])
            pos += 1
        }
        return name
    }

    private func readAttribute() -> ([String: String], Bool) {
        var attribute: [String: String] = [:]
        while pos < character.count {
            skipWhitespace()
            guard pos < character.count else { break }
            if character[pos] == ">" {
                pos += 1
                return (attribute, false)
            }
            if character[pos] == "/" {
                pos += 1
                skipWhitespace()
                if pos < character.count, character[pos] == ">" {
                    pos += 1
                    return (attribute, true)
                }
                continue
            }
            var name = ""
            while pos < character.count, !character[pos].isWhitespace, !"=>/".contains(character[pos]) {
                name.append(character[pos])
                pos += 1
            }
            skipWhitespace()
            var value = ""
            if pos < character.count, character[pos] == "=" {
                pos += 1
                skipWhitespace()
                if pos < character.count, character[pos] == "\"" || character[pos] == "'" {
                    let quote = character[pos]
                    pos += 1
                    while pos < character.count, character[pos] != quote {
                        value.append(character[pos])
                        pos += 1
                    }
                    pos += 1
                } else {
                    while pos < character.count, !character[pos].isWhitespace, character[pos] != ">" {
                        value.append(character[pos])
                        pos += 1
                    }
                }
            }
            if !name.isEmpty {
                attribute[name.lowercased()] = Self.decode(value)
            }
        }
        return (attribute, false)
    }

    private func skipWhitespace() {
        while pos < character.count, character[pos].isWhitespace { pos += 1 }
    }

    private func startsWith(_ pattern: String) -> Bool {
        let m = Array(pattern)
        return pos + m.count <= character.count && Array(character[pos..<pos + m.count]) == m
    }

    private func find(_ pattern: String) -> Int? {
        let m = Array(pattern)
        guard m.count <= character.count else { return nil }
        var i = pos
        while i + m.count <= character.count {
            if Array(character[i..<i + m.count]) == m { return i }
            i += 1
        }
        return nil
    }

    private func findWithoutUpperLowercase(_ pattern: String) -> Int? {
        let m = Array(pattern.lowercased())
        var i = pos
        while i + m.count <= character.count {
            if character[i..<i + m.count].map({ Character($0.lowercased()) }) == m { return i }
            i += 1
        }
        return nil
    }

    // MARK: Entities

    private static let namedEntities: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{00A0}",
        "auml": "ä", "ouml": "ö", "uuml": "ü", "Auml": "Ä", "Ouml": "Ö", "Uuml": "Ü", "szlig": "ß",
        "copy": "©", "ndash": "–", "mdash": "—", "hellip": "…", "rarr": "→", "larr": "←",
    ]

    static func decode(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = ""
        var rest = Substring(text)
        while let amp = rest.firstIndex(of: "&") {
            result += rest[..<amp]
            let byAmp = rest[rest.index(after: amp)...]
            if let semicolon = byAmp.prefix(10).firstIndex(of: ";"),
               let replaces = replace(String(byAmp[..<semicolon])) {
                result += replaces
                rest = byAmp[byAmp.index(after: semicolon)...]
            } else {
                result += "&"
                rest = byAmp
            }
        }
        return result + rest
    }

    private static func replace(_ name: String) -> String? {
        if name.hasPrefix("#x") || name.hasPrefix("#X") {
            return UInt32(name.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String($0) }
        }
        if name.hasPrefix("#") {
            return UInt32(name.dropFirst()).flatMap(Unicode.Scalar.init).map { String($0) }
        }
        return namedEntities[name]
    }
}
