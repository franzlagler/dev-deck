import Foundation

/// Vorlage: das Gerüst einer ganzen neuen Slide – Folienart und Inhalt. Nach dem Einfügen ist der Inhalt gewöhnliches HTML.
/// Jede Vorlage erzeugt eine Slide ohne Befunde; Platzhalter folgen der Sprache des Decks.
public enum Vorlage: String, CaseIterable, Sendable {
    /// Reihenfolge der Galerie: erst die gerahmten Folien, dann die freien; Leer als Rückfallebene zuletzt (ADR 0047).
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

    /// Braucht beim Anlegen ein Bild aus den Medien (ADR 0027): Die App fragt danach, statt einen Platzhalter einzusetzen.
    public var brauchtBild: Bool { self == .vollbild }

    /// Folienart der neuen Slide (ADR 0016).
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

    /// Gerahmt: Das Theme legt das Layout fest (Titelfolie, Agenda, Section, Statement); sonst frei (ADR 0047).
    public var gerahmt: Bool { folienart != .standard }

    /// Titel und Untertitel als Gruppe: immer dabei in Leer, Zwei Spalten und Agenda. Die Titelfolie hat ihren Untertitel
    /// in der eigenen Gruppe, Statement und Section haben keinen.
    private var hatUntertitel: Bool {
        switch self {
        case .leer, .agenda: true
        case .titelfolie, .statement, .section, .vollbild: false
        }
    }

    /// - Parameter mitUntertitel: Titel und Untertitel als `<hgroup>` mit einem `<p>` nach dem Titel – kein `<h2>`,
    ///   damit der Untertitel keine eigene Überschrift wird.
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
            // Für die Galerie mit dem Beispielbild; angelegt wird eine Vollbild-Folie mit `Vorlage.vollbild(…)`.
            let bild = #"<img src="\#(Self.platzhalterbild(in: deck.theme))" alt="\#(t.beispielbild)">"#
            return Self.vollbildHTML(titel: t.unsichtbarerTitel, bild: bild, unterschrift: t.unterschrift)
        }
    }

    /// Vollbild-Folie (ADR 0027): Titel nur für Screenreader, das Bild mit seiner Textalternative aus dem Medium,
    /// eine Bildunterschrift (falls vorhanden) im Kasten. Ohne eigenen Titel ein Platzhalter in der Sprache des Decks.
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

    /// Platzhalterbild der Vollbild-Vorschau: eine Berglandschaft in Tönen aus Nebentext und Hintergrund des Themes – kein
    /// buntes Beispielbild, das zu keinem Theme passt. Nur für die Galerie; angelegt wird die Folie mit einem Medium (ADR 0027).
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

    /// Slides der Folienart Section, in Deck-Reihenfolge.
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
    /// Unterzeile eines Agenda-Punkts: Jeder Punkt hat von Anfang an eine, damit man sie findet und löschen kann.
    var unterzeile: String { deutsch ? "Unterzeile" : "Subline" }
    var aussage: String { deutsch ? "Eine Aussage oder Frage" : "A statement or question" }
    var nachsatz: String { deutsch ? "Optionaler Nachsatz" : "Optional follow-up" }
    var teil: String { deutsch ? "Teil" : "Part" }
    var abschnitt: String { deutsch ? "Titel des Abschnitts" : "Section title" }
    var abschnitte: [String] { deutsch ? ["Erster Abschnitt", "Zweiter Abschnitt", "Dritter Abschnitt"] : ["First section", "Second section", "Third section"] }
}

extension Deck {
    /// Legt eine Slide aus einer Vorlage nach `bezug` an (ohne Bezug am Ende) und gibt ihre ID zurück.
    /// Neue Vollbild-Folie mit einem Bild aus den Medien (ADR 0027).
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
