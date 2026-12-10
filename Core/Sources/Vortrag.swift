import Foundation

/// The course of a talk: current slide and step of code highlighting.
/// „Weiter“ first runs through the steps of a slide, then the next slide;
/// „Zurück“ shows the previous slide at its last step.
public struct Vortrag: Equatable, Sendable {
    public private(set) var deck: Deck
    /// Index of the current slide (from 0).
    public private(set) var folie = 0
    /// Step of code highlighting (0 = no highlighting).
    public private(set) var schritt = 0

    public init(deck: Deck) { self.deck = deck }

    /// Takes over changes to the deck during the talk and keeps the position valid.
    public mutating func aktualisiere(_ neu: Deck) {
        deck = neu
        folie = min(folie, max(0, deck.slides.count - 1))
        schritt = min(schritt, anzahlSchritte(folie))
    }

    public var aktuelleSlide: Slide? { deck.slides.indices.contains(folie) ? deck.slides[folie] : nil }

    /// Index of the next slide; `nil` on the last one.
    public var naechsteFolie: Int? { folie + 1 < deck.slides.count ? folie + 1 : nil }

    public func anzahlSchritte(_ index: Int) -> Int {
        deck.slides.indices.contains(index) ? CodeSchritte.schritte(in: deck.slides[index]).count : 0
    }

    public mutating func weiter() {
        guard !deck.slides.isEmpty else { return }
        if schritt < anzahlSchritte(folie) { schritt += 1 }
        else if folie + 1 < deck.slides.count { folie += 1; schritt = 0 }
    }

    public mutating func zurueck() {
        guard !deck.slides.isEmpty else { return }
        if schritt > 0 { schritt -= 1 }
        else if folie > 0 { folie -= 1; schritt = anzahlSchritte(folie) }
    }

    public mutating func erste() { folie = 0; schritt = 0 }

    public mutating func letzte() { folie = max(0, deck.slides.count - 1); schritt = 0 }

    /// Jumps to slide number `nummer` (from 1); invalid numbers change nothing.
    public mutating func springe(zuFolie nummer: Int) {
        guard (1...max(1, deck.slides.count)).contains(nummer), !deck.slides.isEmpty else { return }
        folie = nummer - 1
        schritt = 0
    }

    /// Announcement for VoiceOver on change.
    public var ansage: String {
        // Announcement by the app for the presenter: in the app language.
        guard let slide = aktuelleSlide else { return L("Keine Folien") }
        if schritt > 0 {
            let schritte = CodeSchritte.schritte(in: slide)
            let zeilen = CodeSchritte.beschreibung(schritte[schritt - 1].zeilen, sprache: Lokalisierung.sprache)
            return L("Schritt \(String(schritt)) von \(String(schritte.count)): \(zeilen)")
        }
        let titel = slide.folientitel.map { ": \($0)" } ?? ""
        return L("Folie \(String(folie + 1)) von \(String(deck.slides.count))") + titel
    }

    /// Violations, reference errors and step errors – for the warning before the start. „Hinweis“ does not warn (ADR 0031).
    public static func offeneProbleme(in deck: Deck) -> Int {
        offeneProbleme(in: deck, befunde: Regelwerk.standard.pruefe(deck))
    }

    /// Like `offeneProbleme(in:)`, with already computed Befunde of the deck (e.g. from the `BefundeSpeicher`):
    /// The check of the whole slides then does not run again.
    public static func offeneProbleme(in deck: Deck, befunde: [Befund]) -> Int {
        befunde.verstoesse.count
            + Verweispruefung.pruefe(deck).count
            + deck.slides.reduce(0) { $0 + CodeSchritte.fehler(in: $1).count }
    }

    /// Befunde the user has to check themselves.
    public static func zuPruefen(in deck: Deck) -> Int {
        zuPruefen(befunde: Regelwerk.standard.pruefe(deck))
    }

    public static func zuPruefen(befunde: [Befund]) -> Int {
        befunde.zuPruefen.count
    }
}
