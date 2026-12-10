import Foundation

/// Overview of the “Findings” tab: Findings per slide and those that concern the whole deck.
public struct FindingsOverview: Equatable, Sendable {
    public struct SlideInfo: Equatable, Sendable {
        public let slideID: Slide.ID
        /// Position in the deck, starting at 1.
        public let number: Int
        public let title: String?
        public let violations: Int
        public let toCheck: Int
    }

    /// Only slides with findings, in deck order.
    public let slides: [SlideInfo]
    /// Findings that concern the deck as a whole.
    public let deck: [Finding]
    public let violations: Int
    public let toCheck: Int
    public let slidesTotal: Int

    public var slidesWithFindings: Int { slides.count }
    public var isEmpty: Bool { violations == 0 && toCheck == 0 }

    public init(deck: Deck, findings: [Finding]) {
        slidesTotal = deck.slides.count
        self.deck = findings.filter { $0.slideID == nil }
        violations = findings.filter { $0.step == .violation }.count
        toCheck = findings.filter { $0.step == .toCheck }.count
        slides = deck.slides.enumerated().compactMap { index, slide in
            let own = findings.filter { $0.slideID == slide.id }
            guard !own.isEmpty else { return nil }
            return SlideInfo(slideID: slide.id, number: index + 1, title: slide.slideTitle,
                         violations: own.filter { $0.step == .violation }.count,
                         toCheck: own.filter { $0.step == .toCheck }.count)
        }
    }
}
