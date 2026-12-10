import AppKit
import DevDeckCore

/// Conversion between the lines of the notes (domain logic, stored as Markdown) and formatted text
/// for the Keynote-like notes field: bold and italic as font, lists as real text lists (TextKit 1,
/// marker as "\t•\t" in the text as in TextEdit). Stage directions remain ordinary text.
enum NotesRichText {
    typealias Line = NotesMarkdown.Line
    typealias Run = NotesMarkdown.Run

    static let size = NSFont.systemFontSize + 1
    static var reason: NSFont { .systemFont(ofSize: size) }

    static func font(bold: Bool, italic: Bool) -> NSFont {
        let basis = NSFont.systemFont(ofSize: size, weight: bold ? .bold : .regular)
        return italic ? NSFontManager.shared.convert(basis, toHaveTrait: .italicFontMask) : basis
    }

    /// As in Markdown: "-" for bullet lists on every level, "1." for numbered lists.
    static let strich = NSTextList.MarkerFormat(rawValue: "-")
    static let number = NSTextList.MarkerFormat(rawValue: "{decimal}.")

    static func brandFormat(_ point: NotesMarkdown.ListItem) -> NSTextList.MarkerFormat {
        point.numbered ? number : strich
    }

    /// Paragraph style of a list item: marker and text indented per level.
    static func style(listen: [NSTextList]) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.paragraphSpacing = 2
        guard !listen.isEmpty else { return style }
        let layer = CGFloat(listen.count - 1)
        style.textLists = listen
        style.tabStops = [NSTextTab(textAlignment: .natural, location: 6 + 20 * layer),
                         NSTextTab(textAlignment: .natural, location: 24 + 20 * layer)]
        style.headIndent = 24 + 20 * layer
        style.defaultTabInterval = 20
        return style
    }

    // MARK: Lines → text

    static func attributed(_ lines: [Line]) -> NSAttributedString {
        let result = NSMutableAttributedString()
        var listen: [NSTextList] = []
        var numbers: [Int] = []
        for (index, line) in lines.enumerated() {
            var mark = ""
            if let point = line.list {
                // Contiguous items share their lists – otherwise the numbering restarts.
                if listen.count > point.layer + 1 {
                    listen.removeLast(listen.count - point.layer - 1)
                    numbers.removeLast(numbers.count - point.layer - 1)
                }
                while listen.count < point.layer + 1 {
                    listen.append(NSTextList(markerFormat: brandFormat(.init(layer: listen.count, numbered: point.numbered)), options: 0))
                    numbers.append(0)
                }
                if listen[point.layer].markerFormat != brandFormat(point) {
                    listen[point.layer] = NSTextList(markerFormat: brandFormat(point), options: 0)
                    numbers[point.layer] = 0
                }
                numbers[point.layer] += 1
                mark = "\t\(listen[point.layer].marker(forItemNumber: numbers[point.layer]))\t"
            } else {
                listen = []
                numbers = []
            }
            let style = style(listen: line.list == nil ? [] : listen)
            let baseAttributes: [NSAttributedString.Key: Any] = [.font: reason, .paragraphStyle: style, .foregroundColor: NSColor.textColor]
            result.append(NSAttributedString(string: mark, attributes: baseAttributes))
            for run in line.runs {
                var attribute = baseAttributes
                attribute[.font] = font(bold: run.bold, italic: run.italic)
                result.append(NSAttributedString(string: run.text, attributes: attribute))
            }
            if index < lines.count - 1 {
                result.append(NSAttributedString(string: "\n", attributes: baseAttributes))
            }
        }
        return result
    }

    // MARK: Text → lines

    static func lines(from text: NSAttributedString) -> [Line] {
        let s = text.string as NSString
        guard s.length > 0 else { return [Line(list: nil, runs: [])] }
        var result: [Line] = []
        var place = 0
        while place < s.length {
            let paragraph = s.paragraphRange(for: NSRange(location: place, length: 0))
            var content = paragraph
            if content.length > 0, s.character(at: NSMaxRange(content) - 1) == 10 { content.length -= 1 }
            result.append(line(text, content))
            place = NSMaxRange(paragraph)
        }
        // A trailing line break does not count: The text view appends one itself at the end when continuing a list.
        return result
    }

    private static func line(_ text: NSAttributedString, _ range: NSRange) -> Line {
        let s = text.string as NSString
        var content = range
        var list: NotesMarkdown.ListItem?
        let stylePlace = min(range.location, max(0, s.length - 1))
        if let style = text.attribute(.paragraphStyle, at: stylePlace, effectiveRange: nil) as? NSParagraphStyle,
           let last = style.textLists.last {
            list = .init(layer: style.textLists.count - 1, numbered: last.isOrdered)
            // The marker "\t…\t" is in the text; it is not part of the content.
            let lineText = s.substring(with: range)
            if let mark = lineText.firstMatch(of: /^\t[^\t\n]*\t/) {
                let length = (String(mark.0) as NSString).length
                content = NSRange(location: range.location + length, length: range.length - length)
            }
        }
        var runs: [Run] = []
        if content.length > 0 {
            text.enumerateAttribute(.font, in: content) { value, part, _ in
                let font = value as? NSFont ?? reason
                let features = NSFontManager.shared.traits(of: font)
                runs.append(Run(text: s.substring(with: part), bold: features.contains(.boldFontMask),
                                   italic: features.contains(.italicFontMask)))
            }
        }
        return Line(list: list, runs: runs)
    }

    /// Markdown → formatted text and back, for comparisons when updating.
    static func text(from markdown: String) -> NSAttributedString { attributed(NotesMarkdown.lines(from: markdown)) }
    static func markdown(from text: NSAttributedString) -> String { NotesMarkdown.markdown(from: lines(from: text)) }

    /// Same content? Trailing line breaks do not count.
    static func equal(_ text: NSAttributedString, _ markdown: String) -> Bool {
        func withoutEnd(_ s: String) -> Substring { s.reversed().drop { $0 == "\n" }.reversed().map(String.init).joined()[...] }
        return withoutEnd(self.markdown(from: text)) == withoutEnd(markdown)
    }
}
