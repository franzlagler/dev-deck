import Foundation

/// Der Ablauf eines Vortrags: aktuelle Folie und Schritt der Code-Hervorhebung.
/// „Weiter“ durchläuft zuerst die Schritte einer Folie, dann die nächste Folie;
/// „Zurück“ zeigt die vorherige Folie in ihrem letzten Schritt.
public struct Vortrag: Equatable, Sendable {
    public private(set) var deck: Deck
    /// Index der aktuellen Folie (ab 0).
    public private(set) var folie = 0
    /// Schritt der Code-Hervorhebung (0 = keine Hervorhebung).
    public private(set) var schritt = 0

    public init(deck: Deck) { self.deck = deck }

    /// Übernimmt Änderungen am Deck während des Vortrags und hält die Position gültig.
    public mutating func aktualisiere(_ neu: Deck) {
        deck = neu
        folie = min(folie, max(0, deck.slides.count - 1))
        schritt = min(schritt, anzahlSchritte(folie))
    }

    public var aktuelleSlide: Slide? { deck.slides.indices.contains(folie) ? deck.slides[folie] : nil }

    /// Index der nächsten Folie; `nil` auf der letzten.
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

    /// Springt zu Folie Nummer `nummer` (ab 1); ungültige Nummern ändern nichts.
    public mutating func springe(zuFolie nummer: Int) {
        guard (1...max(1, deck.slides.count)).contains(nummer), !deck.slides.isEmpty else { return }
        folie = nummer - 1
        schritt = 0
    }

    /// Ansage für VoiceOver beim Wechsel.
    public var ansage: String {
        // Ansage der App für den Vortragenden: in der App-Sprache.
        guard let slide = aktuelleSlide else { return L("Keine Folien") }
        if schritt > 0 {
            let schritte = CodeSchritte.schritte(in: slide)
            let zeilen = CodeSchritte.beschreibung(schritte[schritt - 1].zeilen, sprache: Lokalisierung.sprache)
            return L("Schritt \(String(schritt)) von \(String(schritte.count)): \(zeilen)")
        }
        let titel = slide.folientitel.map { ": \($0)" } ?? ""
        return L("Folie \(String(folie + 1)) von \(String(deck.slides.count))") + titel
    }

    /// Verstöße, Verweisfehler und Schrittfehler – für die Warnung vor dem Start. „Hinweis“ warnt nicht (ADR 0031).
    public static func offeneProbleme(in deck: Deck) -> Int {
        offeneProbleme(in: deck, befunde: Regelwerk.standard.pruefe(deck))
    }

    /// Wie `offeneProbleme(in:)`, mit schon berechneten Befunden des Decks (z. B. aus dem `BefundeSpeicher`):
    /// Die Prüfung der ganzen Folien läuft dann nicht noch einmal.
    public static func offeneProbleme(in deck: Deck, befunde: [Befund]) -> Int {
        befunde.verstoesse.count
            + Verweispruefung.pruefe(deck).count
            + deck.slides.reduce(0) { $0 + CodeSchritte.fehler(in: $1).count }
    }

    /// Befunde, die der Nutzer selbst prüfen muss.
    public static func zuPruefen(in deck: Deck) -> Int {
        zuPruefen(befunde: Regelwerk.standard.pruefe(deck))
    }

    public static func zuPruefen(befunde: [Befund]) -> Int {
        befunde.zuPruefen.count
    }
}
