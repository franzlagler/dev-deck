import Foundation

/// Kind of a slide: a property, not a class in the HTML (ADR 0016).
/// Framed are title slide, Agenda, Section, Statement and Vollbild: only the Theme determines their layout. `standard` is free:
/// There the HTML decides with classes (ADR 0047).
/// The scaffold wraps the content in the matching layout itself.
public enum SlideType: String, Codable, Sendable, CaseIterable {
    case standard, titleSlide, agenda, section, statement, fullscreen

    /// Internal class of the wrapper; `nil` for free slides, for the Agenda and for Vollbild (whose list or figure the scaffold
    /// marks itself).
    public var className: String? {
        switch self {
        case .standard, .agenda, .fullscreen: nil
        case .titleSlide: "title-slide"
        case .section: "section"
        case .statement: "statement"
        }
    }

    public var name: String {
        let name = switch self {
        case .standard: "Free"
        case .titleSlide: "Title slide"
        case .agenda: "Agenda"
        case .fullscreen: "Full screen"
        case .section: "Section"
        case .statement: "Statement"
        }
        return Localization.display(name)
    }

    static func from(className: String) -> SlideType? {
        allCases.first { $0.className == className }
    }

    /// Takes over an outer wrapper of older decks (`<div class="section">…</div>`) as the slide type and removes it.
    /// Only if the wrapper is the only top-level element.
    static func adopt(from html: String) -> (html: String, kind: SlideType?) {
        let trimmed = html.trimmingCharacters(in: .whitespacesAndNewlines)
        // Older agendas: `<ol class="agenda">` is now the slide type; the scaffold sets the class itself.
        if trimmed.wholeMatch(of: /.*<ol class="agenda">.*/.dotMatchesNewlines()) != nil {
            return (html.replacingOccurrences(of: #"<ol class="agenda">"#, with: "<ol>"), .agenda)
        }
        // Older Vollbild slides: `<figure class="fullscreen">` is now the slide type (ADR 0050).
        if trimmed.wholeMatch(of: /.*<figure class="fullscreen">.*/.dotMatchesNewlines()) != nil {
            return (html.replacingOccurrences(of: #"<figure class="fullscreen">"#, with: "<figure>"), .fullscreen)
        }
        guard let hits = trimmed.wholeMatch(of: /<div class="(title-slide|section|statement)">(.*)<\/div>/.dotMatchesNewlines()),
              let kind = from(className: String(hits.1)) else { return (html, nil) }
        let inside = String(hits.2)
        // Only real wrappers: the closing </div> belongs to the outer wrapper if the inside is balanced.
        let on = inside.matches(of: /<div\b/).count, to = inside.matches(of: /<\/div>/).count
        guard on == to else { return (html, nil) }
        let lines = inside.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            line.hasPrefix("  ") ? String(line.dropFirst(2)) : String(line)
        }
        return (lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines), kind)
    }
}

extension Slide {
    /// Slide type, also for older slides in memory whose wrapper is still in the HTML.
    public var effectiveSlideType: SlideType {
        if slideType != .standard { return slideType }
        return SlideType.adopt(from: html).kind ?? .standard
    }
}

extension Deck {
    public mutating func setSlideType(_ kind: SlideType, `for` id: Slide.ID) {
        guard let index = slides.firstIndex(where: { $0.id == id }) else { return }
        slides[index].slideType = kind
    }
}
