import Foundation

/// Overview of the „Befunde“ tab: Befunde per slide and those that concern the whole deck.
public struct Befundeuebersicht: Equatable, Sendable {
    public struct Folie: Equatable, Sendable {
        public let slideID: Slide.ID
        /// Position in the deck, starting at 1.
        public let nummer: Int
        public let titel: String?
        public let verstoesse: Int
        public let zuPruefen: Int
    }

    /// Only slides with Befunde, in deck order.
    public let folien: [Folie]
    /// Befunde that concern the deck as a whole.
    public let deck: [Befund]
    public let verstoesse: Int
    public let zuPruefen: Int
    public let folienGesamt: Int

    public var folienMitBefunden: Int { folien.count }
    public var istLeer: Bool { verstoesse == 0 && zuPruefen == 0 }

    public init(deck: Deck, befunde: [Befund]) {
        folienGesamt = deck.slides.count
        self.deck = befunde.filter { $0.slideID == nil }
        verstoesse = befunde.filter { $0.stufe == .verstoss }.count
        zuPruefen = befunde.filter { $0.stufe == .zuPruefen }.count
        folien = deck.slides.enumerated().compactMap { index, slide in
            let eigene = befunde.filter { $0.slideID == slide.id }
            guard !eigene.isEmpty else { return nil }
            return Folie(slideID: slide.id, nummer: index + 1, titel: slide.folientitel,
                         verstoesse: eigene.filter { $0.stufe == .verstoss }.count,
                         zuPruefen: eigene.filter { $0.stufe == .zuPruefen }.count)
        }
    }
}
