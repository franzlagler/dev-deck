import Foundation

/// Art einer Folie: eine Eigenschaft, nicht eine Klasse im HTML (ADR 0016).
/// Gerahmt sind Titelfolie, Agenda, Section, Statement und Vollbild: Ihr Layout legt allein das Theme fest. Frei ist `standard`:
/// Dort entscheidet das HTML mit Klassen (ADR 0047).
/// Das Gerüst hüllt den Inhalt selbst in die passende Vorlage ein.
public enum Folienart: String, Codable, Sendable, CaseIterable {
    case standard, titelfolie, agenda, section, statement, vollbild

    /// Interne Klasse der Hülle; `nil` bei freien Folien, bei der Agenda und beim Vollbild (deren Liste bzw. Figur das Gerüst
    /// selbst markiert).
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

    /// Übernimmt eine äußere Hülle älterer Decks (`<div class="section">…</div>`) als Folienart und entfernt sie.
    /// Nur wenn die Hülle das einzige Element auf oberster Ebene ist.
    static func uebernimm(aus html: String) -> (html: String, art: Folienart?) {
        let getrimmt = html.trimmingCharacters(in: .whitespacesAndNewlines)
        // Ältere Agenden: `<ol class="agenda">` ist jetzt die Folienart; die Klasse setzt das Gerüst selbst.
        if getrimmt.wholeMatch(of: /.*<ol class="agenda">.*/.dotMatchesNewlines()) != nil {
            return (html.replacingOccurrences(of: #"<ol class="agenda">"#, with: "<ol>"), .agenda)
        }
        // Ältere Vollbild-Folien: `<figure class="fullscreen">` ist jetzt die Folienart (ADR 0050).
        if getrimmt.wholeMatch(of: /.*<figure class="fullscreen">.*/.dotMatchesNewlines()) != nil {
            return (html.replacingOccurrences(of: #"<figure class="fullscreen">"#, with: "<figure>"), .vollbild)
        }
        guard let treffer = getrimmt.wholeMatch(of: /<div class="(title-slide|section|statement)">(.*)<\/div>/.dotMatchesNewlines()),
              let art = aus(klasse: String(treffer.1)) else { return (html, nil) }
        let innen = String(treffer.2)
        // Nur echte Hüllen: Das schließende </div> gehört zur äußeren Hülle, wenn das Innere ausgeglichen ist.
        let auf = innen.matches(of: /<div\b/).count, zu = innen.matches(of: /<\/div>/).count
        guard auf == zu else { return (html, nil) }
        let zeilen = innen.split(separator: "\n", omittingEmptySubsequences: false).map { zeile in
            zeile.hasPrefix("  ") ? String(zeile.dropFirst(2)) : String(zeile)
        }
        return (zeilen.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines), art)
    }
}

extension Slide {
    /// Folienart, auch für ältere Slides im Speicher, deren Hülle noch im HTML steht.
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
