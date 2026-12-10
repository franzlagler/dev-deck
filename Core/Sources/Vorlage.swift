import Foundation

/// Vorlage: the scaffold of an entire new slide – Folienart and content. After insertion the content is ordinary HTML.
/// Every Vorlage produces a slide without Befunde; placeholders follow the deck's language.
public enum Vorlage: String, CaseIterable, Sendable {
    /// Gallery order: first the framed slides, then the free ones; Leer as a fallback last (ADR 0047).
    case titelfolie, agenda, section, statement, vollbild, leer

    public var name: String { Lokalisierung.anzeige(quellName) }

    private var quellName: String {
        switch self {
        case .leer: "Leer"
        case .titelfolie: "Titelfolie"
        case .statement: "Statement"
        case .section: "Section"
        case .agenda: "Agenda"
        case .vollbild: "Vollbild"
        }
    }

    /// Needs an image from the media on creation (ADR 0027): the app asks for it instead of inserting a placeholder.
    public var brauchtBild: Bool { self == .vollbild }

    /// Folienart of the new slide (ADR 0016).
    public var folienart: Folienart {
        switch self {
        case .titelfolie: .titelfolie
        case .statement: .statement
        case .section: .section
        case .agenda: .agenda
        case .vollbild: .vollbild
        default: .standard
        }
    }

    /// Framed: the Theme determines the layout (Titelfolie, Agenda, Section, Statement); otherwise free (ADR 0047).
    public var gerahmt: Bool { folienart != .standard }

    /// Title and subtitle as a group: always included in Leer, Zwei Spalten and Agenda. The Titelfolie has its subtitle
    /// in its own group, Statement and Section have none.
    private var hatUntertitel: Bool {
        switch self {
        case .leer, .agenda: true
        case .titelfolie, .statement, .section, .vollbild: false
        }
    }

    /// - Parameter mitUntertitel: title and subtitle as `<hgroup>` with a `<p>` after the title – no `<h2>`,
    ///   so that the subtitle does not become a heading of its own.
    public func html(in deck: Deck) -> String {
        let t = Platzhalter(deutsch: deck.sprache.lowercased().hasPrefix("de"))
        func kopf(_ h1: String) -> String {
            guard hatUntertitel else { return h1 }
            return "<hgroup>\n  \(h1)\n  <p>\(t.untertitel)</p>\n</hgroup>"
        }
        let titel = kopf("<h2>\(t.titel)</h2>")
        switch self {
        case .leer:
            return titel
        case .titelfolie:
            return """
            <hgroup>
              <h2>\(t.praesentation)</h2>
              <p>\(t.untertitel)</p>
            </hgroup>
            """
        case .statement:
            return """
            <h2>\(t.aussage)</h2>
            <p>\(t.nachsatz)</p>
            """
        case .section:
            return """
            <p>\(t.teil) \(Self.sections(in: deck).count + 1)</p>
            <h2>\(t.abschnitt)</h2>
            """
        case .agenda:
            let titel = Self.sections(in: deck).compactMap(\.folientitel)
            let punkte = (titel.isEmpty ? t.abschnitte : titel.map(CodeBlock.maskiert))
                .map { "  <li>\($0)<p>\(t.unterzeile)</p></li>" }.joined(separator: "\n")
            return """
            \(kopf("<h2>Agenda</h2>"))
            <ol>
            \(punkte)
            </ol>
            """
        case .vollbild:
            // For the gallery with the sample image; the slide is created as a full-screen slide with `Vorlage.vollbild(…)`.
            let bild = #"<img src="\#(Self.platzhalterbild(in: deck.theme))" alt="\#(t.beispielbild)">"#
            return Self.vollbildHTML(titel: t.unsichtbarerTitel, bild: bild, unterschrift: t.unterschrift)
        }
    }

    /// Full-screen slide (ADR 0027): title for screen readers only, the image with its text alternative from the medium,
    /// a caption (if present) in the box. Without its own title a placeholder in the deck's language.
    public static func vollbild(titel: String, medium: String, unterschrift: String, in deck: Deck) -> String {
        let t = Platzhalter(deutsch: deck.sprache.lowercased().hasPrefix("de"))
        let eigenerTitel = titel.trimmingCharacters(in: .whitespacesAndNewlines)
        return vollbildHTML(titel: eigenerTitel.isEmpty ? t.unsichtbarerTitel : CodeBlock.maskiert(eigenerTitel),
                            bild: deck.bildHTML(fuerMedium: medium),
                            unterschrift: CodeBlock.maskiert(unterschrift.trimmingCharacters(in: .whitespacesAndNewlines)))
    }

    private static func vollbildHTML(titel: String, bild: String, unterschrift: String) -> String {
        var html = "<h2 class=\"visually-hidden\">\(titel)</h2>\n<figure>\n  \(bild)"
        if !unterschrift.isEmpty { html += "\n  <figcaption>\(unterschrift)</figcaption>" }
        return html + "\n</figure>"
    }

    /// Placeholder image of the full-screen preview: a mountain landscape in tones of secondary text and background of the Theme – not a
    /// colorful sample image that fits no Theme. Only for the gallery; the slide is created with a medium (ADR 0027).
    static func platzhalterbild(in theme: Theme) -> String {
        let vorn = Farbe(css: theme.wert("color-text-muted")) ?? Farbe(rot: 110, gruen: 110, blau: 115)
        let hinten = Farbe(css: theme.wert("color-background")) ?? Farbe(rot: 255, gruen: 255, blau: 255)
        func ton(_ anteil: Double) -> String {
            func mix(_ a: Int, _ b: Int) -> Int { Int((Double(a) * anteil + Double(b) * (1 - anteil)).rounded()) }
            return Farbe(rot: mix(vorn.rot, hinten.rot), gruen: mix(vorn.gruen, hinten.gruen), blau: mix(vorn.blau, hinten.blau)).hex
        }
        let leicht = ton(0.25), kraeftig = ton(0.5)
        let svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 160 90' preserveAspectRatio='xMidYMid slice'>"
            + "<rect width='160' height='90' fill='\(hinten.hex)'/>"
            + "<circle cx='118' cy='26' r='9' fill='\(leicht)'/>"
            + "<path d='M0 90V62l30-26 24 20 30-34 34 36 42-16v48z' fill='\(leicht)'/>"
            + "<path d='M0 90V74l34-18 30 18 36-24 60 26v14z' fill='\(kraeftig)'/></svg>"
        let kodiert = svg.replacingOccurrences(of: "<", with: "%3C").replacingOccurrences(of: ">", with: "%3E")
            .replacingOccurrences(of: "#", with: "%23")
        return "data:image/svg+xml;charset=utf-8," + kodiert
    }

    /// Slides of the Folienart Section, in deck order.
    static func sections(in deck: Deck) -> [Slide] {
        deck.slides.filter { $0.wirksameFolienart == .section }
    }
}

private struct Platzhalter {
    let deutsch: Bool

    var titel: String { deutsch ? "Titel" : "Title" }
    var unsichtbarerTitel: String { deutsch ? "Unsichtbarer Titel" : "Hidden title" }
    var beispielbild: String { deutsch ? "Beispielbild: Berglandschaft" : "Sample image: mountain landscape" }
    var unterschrift: String { deutsch ? "Bildunterschrift" : "Caption" }
    var praesentation: String { deutsch ? "Titel der Präsentation" : "Presentation title" }
    var untertitel: String { deutsch ? "Untertitel" : "Subtitle" }
    /// Subline of an agenda item: every item has one from the start so that you can find and delete it.
    var unterzeile: String { deutsch ? "Unterzeile" : "Subline" }
    var aussage: String { deutsch ? "Eine Aussage oder Frage" : "A statement or question" }
    var nachsatz: String { deutsch ? "Optionaler Nachsatz" : "Optional follow-up" }
    var teil: String { deutsch ? "Teil" : "Part" }
    var abschnitt: String { deutsch ? "Titel des Abschnitts" : "Section title" }
    var abschnitte: [String] { deutsch ? ["Erster Abschnitt", "Zweiter Abschnitt", "Dritter Abschnitt"] : ["First section", "Second section", "Third section"] }
}

extension Deck {
    /// Creates a slide from a Vorlage after `bezug` (at the end without a reference) and returns its ID.
    /// New full-screen slide with an image from the media (ADR 0027).
    public mutating func neueVollbildSlide(nach bezug: Slide.ID?, titel: String, medium: String, unterschrift: String) -> Slide.ID {
        let html = Vorlage.vollbild(titel: titel, medium: medium, unterschrift: unterschrift, in: self)
        let id = neueSlide(nach: bezug)
        if let index = slides.firstIndex(where: { $0.id == id }) {
            slides[index].html = html
            slides[index].folienart = .vollbild
        }
        return id
    }

    public mutating func neueSlide(nach bezug: Slide.ID?, vorlage: Vorlage) -> Slide.ID {
        let html = vorlage.html(in: self)
        let id = neueSlide(nach: bezug)
        if let index = slides.firstIndex(where: { $0.id == id }) {
            slides[index].html = html
            slides[index].folienart = vorlage.folienart
        }
        return id
    }
}
