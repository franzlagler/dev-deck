import Foundation
import Testing
@testable import DevDeckCore

/// Ensures that the bundled example deck is readable and shows the expected findings.
@Suite("Example deck")
struct ExampleDeckTests {
    private var demoURL: URL {
        URL(filePath: #filePath)
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Core
            .deletingLastPathComponent() // project root
            .appending(path: "Examples/Demo.devdeck")
    }

    @Test func demoDeckShowsFindingsOnlyOnFaultySlides() throws {
        let deck = try Deck(package: FileWrapper(url: demoURL))
        let findings = Rules.standard.check(deck)
        #expect(deck.slides.map(\.id) == ["title", "code", "building-blocks", "quote", "without-title", "duplicate-title", "barriers"])
        #expect(Set(findings.compactMap(\.slideID)) == ["without-title", "duplicate-title", "barriers"])
        #expect(findings.allSatisfy { !$0.concernsDeck })
    }

    @Test func demoDeckHasBeImageAndNoReferenceErrors() throws {
        let deck = try Deck(package: FileWrapper(url: demoURL))
        #expect(deck.media.keys.sorted() == ["architecture.svg"])
        #expect(ReferenceCheck.check(deck).isEmpty)
    }

    @Test func barriersSlideShowsEachRuleOnce() throws {
        let deck = try Deck(package: FileWrapper(url: demoURL))
        let rules = Rules.standard.check(deck).filter { $0.slideID == "barriers" }.map(\.rule)
        #expect(rules == [.headings, .textAlternative, .links, .tables, .tablesNames])
    }
}
