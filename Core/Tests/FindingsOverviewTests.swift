import Foundation
import Testing
@testable import DevDeckCore

@Suite("Findings overview")
struct FindingsOverviewTests {
    private let deck = Deck(language: "de", slides: [
        Slide(id: "a", html: "<h2>One</h2>"),
        Slide(id: "b", html: "<h2>Two</h2>"),
        Slide(id: "c", html: "<p>Without title</p>"),
    ])

    private func finding(_ id: Slide.ID?, _ step: Finding.Step = .violation) -> Finding {
        Finding(rule: .textAlternative, slideID: id, message: "m", step: step)
    }

    @Test func countsJeSlideAndOnlySlidesWithFindings() {
        let overview = FindingsOverview(deck: deck, findings: [finding("c"), finding("a"), finding("a", .toCheck), finding("c")])
        #expect(overview.slides.map(\.slideID) == ["a", "c"])
        #expect(overview.slides[0].number == 1 && overview.slides[0].title == "One")
        #expect(overview.slides[0].violations == 1 && overview.slides[0].toCheck == 1)
        #expect(overview.slides[1].number == 3 && overview.slides[1].title == nil)
        #expect(overview.slides[1].violations == 2)
    }

    @Test func sumsAndDeckFindings() {
        let overview = FindingsOverview(deck: deck, findings: [finding("a"), finding(nil, .toCheck), finding("b", .toCheck)])
        #expect(overview.violations == 1)
        #expect(overview.toCheck == 2)
        #expect(overview.slidesWithFindings == 2)
        #expect(overview.slidesTotal == 3)
        #expect(overview.deck.count == 1)
        #expect(overview.slides.count == 2)
    }

    @Test func emptyWithoutFindings() {
        let overview = FindingsOverview(deck: deck, findings: [])
        #expect(overview.isEmpty)
    }
}
