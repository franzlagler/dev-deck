import Foundation

/// Remembers the findings of each slide as long as the slide does not change: while typing, only the changed slide is checked
/// again instead of the whole deck. The rules of a slide depend only on the slide itself; the rules of the deck
/// (Theme, order, language) run every time, they are cheap.
public final class FindingsStorage: @unchecked Sendable {
    private let lock = NSLock()
    private var perSlide: [String: (slide: Slide, findings: [Finding])] = [:]
    private var last: (deck: Deck, findings: [Finding])?

    public init() {}

    public func check(_ deck: Deck, with rules: Rules = .standard) -> [Finding] {
        lock.lock()
        defer { lock.unlock() }
        if let last, last.deck == deck { return last.findings }
        var new: [String: (slide: Slide, findings: [Finding])] = [:]
        var slidesFindings: [Finding] = []
        for slide in deck.slides {
            let findings: [Finding]
            if let alt = perSlide[slide.id], alt.slide == slide {
                findings = alt.findings
            } else {
                findings = rules.check(slide)
            }
            new[slide.id] = (slide, findings)
            slidesFindings += findings
        }
        perSlide = new
        let result = rules.rules.flatMap { $0.checkDeck(deck) } + slidesFindings
        last = (deck, result)
        return result
    }
}
