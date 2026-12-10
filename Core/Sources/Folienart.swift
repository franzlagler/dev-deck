import Foundation

/// Kind of a slide: a property, not a class in the HTML (ADR 0016).
/// Framed are Titelfolie, Agenda, Section, Statement and Vollbild: only the Theme determines their layout. `standard` is free:
/// There the HTML decides with classes (ADR 0047).
/// The scaffold wraps the content in the matching Vorlage itself.
public enum Folienart: String, Codable, Sendable, CaseIterable {
    case standard, titelfolie, agenda, section, statement, vollbild

    /// Internal class of the wrapper; `nil` for free slides, for the Agenda and for Vollbild (whose list or figure the scaffold
    /// marks itself).
    public var klasse: String? {
        switch self {
        case .standard, .agenda, .vollbild: nil
        case .titelfolie: "title-slide"
        case .section: "section"
        case .statement: "statement"
        }
    }

    public var name: String {
        let name = switch self {
        case .standard: "Frei"
        case .titelfolie: "Titelfolie"
        case .agenda: "Agenda"
        case .vollbild: "Vollbild"
        case .section: "Section"
        case .statement: "Statement"
        }
        return Lokalisierung.anzeige(name)
    }

    static func aus(klasse: String) -> Folienart? {
        allCases.first { $0.klasse == klasse }
    }

    /// Takes over an outer wrapper of older decks (`<div class="section">…</div>`) as the Folienart and removes it.
    /// Only if the wrapper is the only top-level element.
    static func uebernimm(aus html: String) -> (html: String, art: Folienart?) {
        let getrimmt = html.trimmingCharacters(in: .whitespacesAndNewlines)
        // Older agendas: `<ol class="agenda">` is now the Folienart; the scaffold sets the class itself.
        if getrimmt.wholeMatch(of: /.*<ol class="agenda">.*/.dotMatchesNewlines()) != nil {
            return (html.replacingOccurrences(of: #"<ol class="agenda">"#, with: "<ol>"), .agenda)
        }
        // Older Vollbild slides: `<figure class="fullscreen">` is now the Folienart (ADR 0050).
        if getrimmt.wholeMatch(of: /.*<figure class="fullscreen">.*/.dotMatchesNewlines()) != nil {
            return (html.replacingOccurrences(of: #"<figure class="fullscreen">"#, with: "<figure>"), .vollbild)
        }
        guard let treffer = getrimmt.wholeMatch(of: /<div class="(title-slide|section|statement)">(.*)<\/div>/.dotMatchesNewlines()),
              let art = aus(klasse: String(treffer.1)) else { return (html, nil) }
        let innen = String(treffer.2)
        // Only real wrappers: the closing </div> belongs to the outer wrapper if the inside is balanced.
        let auf = innen.matches(of: /<div\b/).count, zu = innen.matches(of: /<\/div>/).count
        guard auf == zu else { return (html, nil) }
        let zeilen = innen.split(separator: "\n", omittingEmptySubsequences: false).map { zeile in
            zeile.hasPrefix("  ") ? String(zeile.dropFirst(2)) : String(zeile)
        }
        return (zeilen.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines), art)
    }
}

extension Slide {
    /// Folienart, also for older slides in memory whose wrapper is still in the HTML.
    public var wirksameFolienart: Folienart {
        if folienart != .standard { return folienart }
        return Folienart.uebernimm(aus: html).art ?? .standard
    }
}

extension Deck {
    public mutating func setzeFolienart(_ art: Folienart, fuer id: Slide.ID) {
        guard let index = slides.firstIndex(where: { $0.id == id }) else { return }
        slides[index].folienart = art
    }
}
