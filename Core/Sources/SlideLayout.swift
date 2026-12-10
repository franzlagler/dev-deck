import Foundation

/// Layout: the scaffold of an entire new slide – slide type and content. After insertion the content is ordinary HTML.
/// Every layout produces a slide without findings; placeholders follow the deck's language.
public enum SlideLayout: String, CaseIterable, Sendable {
    /// Gallery order: first the framed slides, then the free ones; Leer as a fallback last (ADR 0047).
    case titleSlide, agenda, section, statement, fullscreen, empty

    public var name: String { Localization.display(sourceName) }

    private var sourceName: String {
        switch self {
        case .empty: "Blank"
        case .titleSlide: "Title slide"
        case .statement: "Statement"
        case .section: "Section"
        case .agenda: "Agenda"
        case .fullscreen: "Full screen"
        }
    }

    /// Needs an image from the media on creation (ADR 0027): the app asks for it instead of inserting a placeholder.
    public var needsImage: Bool { self == .fullscreen }

    /// Slide type of the new slide (ADR 0016).
    public var slideType: SlideType {
        switch self {
        case .titleSlide: .titleSlide
        case .statement: .statement
        case .section: .section
        case .agenda: .agenda
        case .fullscreen: .fullscreen
        default: .standard
        }
    }

    /// Framed: the Theme determines the layout (title slide, Agenda, Section, Statement); otherwise free (ADR 0047).
    public var framed: Bool { slideType != .standard }

    /// Title and subtitle as a group: always included in Leer, Zwei Spalten and Agenda. The title slide has its subtitle
    /// in its own group, Statement and Section have none.
    private var hasSubtitle: Bool {
        switch self {
        case .empty, .agenda: true
        case .titleSlide, .statement, .section, .fullscreen: false
        }
    }

    /// - Parameter mitUntertitel: title and subtitle as `<hgroup>` with a `<p>` after the title – no `<h2>`,
    ///   so that the subtitle does not become a heading of its own.
    public func html(in deck: Deck) -> String {
        let t = Placeholder(german: deck.language.lowercased().hasPrefix("de"))
        func header(_ h1: String) -> String {
            guard hasSubtitle else { return h1 }
            return "<hgroup>\n  \(h1)\n  <p>\(t.subtitle)</p>\n</hgroup>"
        }
        let title = header("<h2>\(t.title)</h2>")
        switch self {
        case .empty:
            return title
        case .titleSlide:
            return """
            <hgroup>
              <h2>\(t.presentation)</h2>
              <p>\(t.subtitle)</p>
            </hgroup>
            """
        case .statement:
            return """
            <h2>\(t.statement)</h2>
            <p>\(t.postscript)</p>
            """
        case .section:
            return """
            <p>\(t.part) \(Self.sections(in: deck).count + 1)</p>
            <h2>\(t.section)</h2>
            """
        case .agenda:
            let title = Self.sections(in: deck).compactMap(\.slideTitle)
            let points = (title.isEmpty ? t.sections : title.map(CodeBlock.masked))
                .map { "  <li>\($0)<p>\(t.subline)</p></li>" }.joined(separator: "\n")
            return """
            \(header("<h2>Agenda</h2>"))
            <ol>
            \(points)
            </ol>
            """
        case .fullscreen:
            // For the gallery with the sample image; the slide is created as a full-screen slide with `SlideLayout.fullscreen(…)`.
            let image = #"<img src="\#(Self.placeholderImage(in: deck.theme))" alt="\#(t.sampleImage)">"#
            return Self.fullscreenHTML(title: t.invisibleTitle, image: image, caption: t.caption)
        }
    }

    /// Full-screen slide (ADR 0027): title for screen readers only, the image with its text alternative from the medium,
    /// a caption (if present) in the box. Without its own title a placeholder in the deck's language.
    public static func fullscreen(title: String, medium: String, caption: String, in deck: Deck) -> String {
        let t = Placeholder(german: deck.language.lowercased().hasPrefix("de"))
        let ownTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return fullscreenHTML(title: ownTitle.isEmpty ? t.invisibleTitle : CodeBlock.masked(ownTitle),
                            image: deck.imageHTML(forMedium: medium),
                            caption: CodeBlock.masked(caption.trimmingCharacters(in: .whitespacesAndNewlines)))
    }

    private static func fullscreenHTML(title: String, image: String, caption: String) -> String {
        var html = "<h2 class=\"visually-hidden\">\(title)</h2>\n<figure>\n  \(image)"
        if !caption.isEmpty { html += "\n  <figcaption>\(caption)</figcaption>" }
        return html + "\n</figure>"
    }

    /// Placeholder image of the full-screen preview: a mountain landscape in tones of secondary text and background of the Theme – not a
    /// colorful sample image that fits no Theme. Only for the gallery; the slide is created with a medium (ADR 0027).
    static func placeholderImage(in theme: Theme) -> String {
        let front = RGBColor(css: theme.value("color-text-muted")) ?? RGBColor(red: 110, green: 110, blue: 115)
        let back = RGBColor(css: theme.value("color-background")) ?? RGBColor(red: 255, green: 255, blue: 255)
        func tone(_ share: Double) -> String {
            func mix(_ a: Int, _ b: Int) -> Int { Int((Double(a) * share + Double(b) * (1 - share)).rounded()) }
            return RGBColor(red: mix(front.red, back.red), green: mix(front.green, back.green), blue: mix(front.blue, back.blue)).hex
        }
        let light = tone(0.25), strong = tone(0.5)
        let svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 160 90' preserveAspectRatio='xMidYMid slice'>"
            + "<rect width='160' height='90' fill='\(back.hex)'/>"
            + "<circle cx='118' cy='26' r='9' fill='\(light)'/>"
            + "<path d='M0 90V62l30-26 24 20 30-34 34 36 42-16v48z' fill='\(light)'/>"
            + "<path d='M0 90V74l34-18 30 18 36-24 60 26v14z' fill='\(strong)'/></svg>"
        let encoded = svg.replacingOccurrences(of: "<", with: "%3C").replacingOccurrences(of: ">", with: "%3E")
            .replacingOccurrences(of: "#", with: "%23")
        return "data:image/svg+xml;charset=utf-8," + encoded
    }

    /// Slides of the slide type Section, in deck order.
    static func sections(in deck: Deck) -> [Slide] {
        deck.slides.filter { $0.effectiveSlideType == .section }
    }
}

private struct Placeholder {
    let german: Bool

    var title: String { german ? "Titel" : "Title" }
    var invisibleTitle: String { german ? "Unsichtbarer Titel" : "Hidden title" }
    var sampleImage: String { german ? "Beispielbild: Berglandschaft" : "Sample image: mountain landscape" }
    var caption: String { german ? "Bildunterschrift" : "Caption" }
    var presentation: String { german ? "Titel der Präsentation" : "Presentation title" }
    var subtitle: String { german ? "Untertitel" : "Subtitle" }
    /// Subline of an agenda item: every item has one from the start so that you can find and delete it.
    var subline: String { german ? "Unterzeile" : "Subline" }
    var statement: String { german ? "Eine Aussage oder Frage" : "A statement or question" }
    var postscript: String { german ? "Optionaler Nachsatz" : "Optional follow-up" }
    var part: String { german ? "Teil" : "Part" }
    var section: String { german ? "Titel des Abschnitts" : "Section title" }
    var sections: [String] { german ? ["Erster Abschnitt", "Zweiter Abschnitt", "Dritter Abschnitt"] : ["First section", "Second section", "Third section"] }
}

extension Deck {
    /// Creates a slide from a layout after `bezug` (at the end without a reference) and returns its ID.
    /// New full-screen slide with an image from the media (ADR 0027).
    public mutating func newFullscreenSlide(by reference: Slide.ID?, title: String, medium: String, caption: String) -> Slide.ID {
        let html = SlideLayout.fullscreen(title: title, medium: medium, caption: caption, in: self)
        let id = newSlide(by: reference)
        if let index = slides.firstIndex(where: { $0.id == id }) {
            slides[index].html = html
            slides[index].slideType = .fullscreen
        }
        return id
    }

    public mutating func newSlide(by reference: Slide.ID?, layout: SlideLayout) -> Slide.ID {
        let html = layout.html(in: self)
        let id = newSlide(by: reference)
        if let index = slides.firstIndex(where: { $0.id == id }) {
            slides[index].html = html
            slides[index].slideType = layout.slideType
        }
        return id
    }
}
