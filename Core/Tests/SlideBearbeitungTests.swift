import Testing
@testable import DevDeckCore

@Suite("Slides bearbeiten")
struct SlideEditingTests {
    private func deck(_ ids: String...) -> Deck {
        Deck(language: "de", slides: ids.map { Slide(id: $0, html: "<h2>\($0)</h2>") })
    }

    // MARK: Anlegen

    @Test func newSlideIsByTheSpecifiedInserted() {
        var d = deck("a", "b")
        let id = d.newSlide(by: "a")
        #expect(d.slides.map(\.id) == ["a", id, "b"])
    }

    @Test func newSlideWithoutReferenceGoesAtTheEnd() {
        var d = deck("a")
        let id = d.newSlide(by: nil)
        #expect(d.slides.map(\.id) == ["a", id])
    }

    @Test func newSlideHasSlideTitleAndNoFinding() {
        var d = deck("a")
        let id = d.newSlide(by: nil)
        let slide = d.slides.first { $0.id == id }!
        #expect(Rules.standard.check(slide).isEmpty)
    }

    @Test func newSlideIDsAreUnique() {
        var d = deck("slide-1", "slide-2")
        let first = d.newSlide(by: nil)
        let second = d.newSlide(by: nil)
        #expect(Set(d.slides.map(\.id)).count == 4)
        #expect(first != second)
    }

    @Test func newSlideIDSuitsAsFileName() {
        var d = deck("a")
        let id = d.newSlide(by: nil)
        #expect(id.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" })
    }

    // MARK: Delete

    @Test func deleteRemovedTheSlide() {
        var d = deck("a", "b", "c")
        d.deleteSlide("b")
        #expect(d.slides.map(\.id) == ["a", "c"])
    }

    @Test func deleteTheLastSlideYieldsEmptyDeck() throws {
        var d = deck("a")
        d.deleteSlide("a")
        #expect(d.slides.isEmpty)
        #expect(try Deck(package: d.package()) == d)
    }

    // MARK: Umsortieren

    @Test func moveByBottom() {
        var d = deck("a", "b", "c")
        d.moveSlides(of: [0], by: 3)
        #expect(d.slides.map(\.id) == ["b", "c", "a"])
    }

    @Test func moveByUp() {
        var d = deck("a", "b", "c")
        d.moveSlides(of: [2], by: 0)
        #expect(d.slides.map(\.id) == ["c", "a", "b"])
    }

    @Test func moveMultipleSlides() {
        var d = deck("a", "b", "c", "d")
        d.moveSlides(of: [0, 2], by: 4)
        #expect(d.slides.map(\.id) == ["b", "d", "a", "c"])
    }

    @Test func aSlideByUpMove() {
        var d = deck("a", "b", "c")
        d.advanceSlide("c", for: -1)
        #expect(d.slides.map(\.id) == ["a", "c", "b"])
    }

    @Test func moveOverTheMarginStaysUnchanged() {
        var d = deck("a", "b")
        d.advanceSlide("a", for: -1)
        d.advanceSlide("b", for: 1)
        #expect(d.slides.map(\.id) == ["a", "b"])
    }

    // MARK: Bearbeiten

    @Test func htmlChangeUpdatesFindings() {
        var d = deck("a")
        d.setHTML("<p>kein Titel</p>", for: "a")
        #expect(Rules.standard.check(d).map(\.rule) == [.slideTitle])
        d.setHTML("<h2>Wieder da</h2>", for: "a")
        #expect(Rules.standard.check(d).isEmpty)
    }
}
