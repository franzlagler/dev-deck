import Foundation

/// Text version: accessible companion text to a visual export (ADR 0008).
/// A single HTML file without styling – no CSS, no JavaScript, no media.
/// Images appear in it as their text alternative, code completely as text, building blocks as normal lists.
public enum TextVersion {
    /// - Parameter mitNotizen: include speaker notes – exactly when they are also in the PDF.
    public static func html(`for` deck: Deck, withNotes: Bool, author: String = "") -> String {
        let texts = DeckTexts(language: deck.language)
        let title = deck.slides.first?.slideTitle ?? texts.presentation
        let count = deck.slides.count
        let slides = deck.slides.enumerated().map { index, slide -> String in
            let heading = texts.slideNumber(index + 1) + (slide.slideTitle.map { ": \($0)" } ?? "")
            var block = "<section>\n<h2>\(CodeBlock.masked(heading))</h2>\n"
            block += content(slide, texts: texts)
            let notes = NotesHTML.html(slide.notes)
            if withNotes, !notes.isEmpty {
                block += "\n<h3>\(texts.speakerNotes)</h3>\n" + notes
            }
            return block + "\n</section>"
        }.joined(separator: "\n")

        return """
        <!doctype html>
        <html lang="\(attribute(deck.language))">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">\(HTMLExport.authorMeta(author))
        <title>\(CodeBlock.masked(title)) – \(texts.textVersion)</title>
        </head>
        <body>
        <main>
        <h1>\(CodeBlock.masked(title))</h1>
        <p>\(texts.textVersionIntroduction(count))</p>
        \(slides)
        </main>
        </body>
        </html>
        """
    }

    // MARK: Content of a slide

    /// The slide content without styling. The slide title (`<h2>`) is already in the slide heading;
    /// the slide's further headings already sit below it from `<h3>` (ADR 0035).
    static func content(_ slide: Slide, texts: DeckTexts = DeckTexts(language: "de")) -> String {
        let root = HTMLFragment(slide.html).root
        let titleElement = slide.slideTitle == nil ? nil
            : root.descendants("h2").first { !$0.normalizedText.isEmpty }
        return root.childrenNode
            .map { serialize($0, parent: root, title: titleElement, texts: texts) }
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static let emptyElements: Set<String> = ["area", "base", "br", "col", "embed", "hr", "img", "input",
                                                      "link", "meta", "source", "track", "wbr"]
    /// Elements that carry only styling or behavior.
    private static let droppedElements: Set<String> = ["style", "script", "template", "noscript", "link", "meta"]
    /// Elements in which a text alternative may appear as its own paragraph.
    private static let blockParent: Set<String> = ["#fragment", "div", "section", "article", "aside", "figure",
                                                   "main", "header", "footer", "blockquote", "li", "td", "th", "dd"]
    /// Attributes with meaning; everything else (class, style, data-*) is styling.
    private static let preservedAttribute: Set<String> = [
        "href", "lang", "dir", "id", "colspan", "rowspan", "scope", "headers", "abbr", "datetime", "cite",
        "start", "reversed", "aria-label", "aria-labelledby", "aria-describedby",
    ]

    private static func serialize(_ node: HTMLNode, parent: HTMLElement, title: HTMLElement?, texts: DeckTexts) -> String {
        switch node {
        case .text(let text):
            return CodeBlock.masked(text)
        case .element(let e):
            if droppedElements.contains(e.name) || e.attribute("hidden") != nil
                || e.attribute("aria-hidden")?.lowercased() == "true" || e === title {
                return ""
            }
            switch e.name {
            case "img":
                let alt = e.attribute("alt")?.normalized ?? ""
                return e.isExplicitlyDecorative || alt.isEmpty ? "" : alternative(texts.image(alt), in: parent)
            case "svg":
                let name = (e.attribute("aria-label") ?? e.children("title").first?.text ?? "").normalized
                return e.isExplicitlyDecorative || name.isEmpty ? "" : alternative(texts.graphic(name), in: parent)
            case "video", "audio":
                // Instead of the video, its caption appears in the text version (ADR 0014).
                return ""
            case "code" where parent.name == "pre":
                return "<code>\(CodeBlock.masked(e.text))</code>"
            default:
                break
            }
            let name = e.name
            let attribute = e.attribute.keys.filter(preservedAttribute.contains).sorted()
                .map { " \($0)=\"\(attribute(e.attribute[$0]!))\"" }.joined()
            let header = "<\(name)\(attribute)>"
            if emptyElements.contains(e.name) { return header }
            var content = e.childrenNode.map { serialize($0, parent: e, title: title, texts: texts) }.joined()
            // Callouts: without an icon, their label appears as text before them (ADR 0026).
            let classes = (e.attribute("class") ?? "").split(separator: " ")
            if let variant = CalloutVariant.allCases.first(where: { classes.contains(Substring("callout-\($0.rawValue)")) }) {
                content = "<p><strong>\(CodeBlock.masked(variant.label(language: texts.german ? "de" : "en"))):</strong></p>" + content
            }
            return header + content + "</\(name)>"
        }
    }

    /// Text alternative in place of an image: as a paragraph where one may appear, otherwise as text in the flow.
    private static func alternative(_ text: String, in parent: HTMLElement) -> String {
        let masked = CodeBlock.masked(text)
        return blockParent.contains(parent.name) ? "<p>\(masked)</p>" : masked
    }

    private static func attribute(_ value: String) -> String {
        CodeBlock.masked(value).replacingOccurrences(of: "\"", with: "&quot;")
    }
}
