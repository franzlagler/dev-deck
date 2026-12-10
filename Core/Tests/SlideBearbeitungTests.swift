import Testing
@testable import DevDeckCore

@Suite("Slides bearbeiten")
struct SlideBearbeitungTests {
    private func deck(_ ids: String...) -> Deck {
        Deck(sprache: "de", slides: ids.map { Slide(id: $0, html: "<h2>\($0)</h2>") })
    }

    // MARK: Anlegen

    @Test func neueSlideWirdNachDerAngegebenenEingefuegt() {
        var d = deck("a", "b")
        let id = d.neueSlide(nach: "a")
        #expect(d.slides.map(\.id) == ["a", id, "b"])
    }

    @Test func neueSlideOhneBezugKommtAnsEnde() {
        var d = deck("a")
        let id = d.neueSlide(nach: nil)
        #expect(d.slides.map(\.id) == ["a", id])
    }

    @Test func neueSlideHatFolientitelUndKeinenBefund() {
        var d = deck("a")
        let id = d.neueSlide(nach: nil)
        let slide = d.slides.first { $0.id == id }!
        #expect(Regelwerk.standard.pruefe(slide).isEmpty)
    }

    @Test func neueSlideIDsSindEindeutig() {
        var d = deck("slide-1", "slide-2")
        let erste = d.neueSlide(nach: nil)
        let zweite = d.neueSlide(nach: nil)
        #expect(Set(d.slides.map(\.id)).count == 4)
        #expect(erste != zweite)
    }

    @Test func neueSlideIDTaugtAlsDateiname() {
        var d = deck("a")
        let id = d.neueSlide(nach: nil)
        #expect(id.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" })
    }

    // MARK: Löschen

    @Test func loeschenEntferntDieSlide() {
        var d = deck("a", "b", "c")
        d.loescheSlide("b")
        #expect(d.slides.map(\.id) == ["a", "c"])
    }

    @Test func loeschenDerLetztenSlideErgibtLeeresDeck() throws {
        var d = deck("a")
        d.loescheSlide("a")
        #expect(d.slides.isEmpty)
        #expect(try Deck(package: d.package()) == d)
    }

    // MARK: Umsortieren

    @Test func verschiebenNachUnten() {
        var d = deck("a", "b", "c")
        d.verschiebeSlides(von: [0], nach: 3)
        #expect(d.slides.map(\.id) == ["b", "c", "a"])
    }

    @Test func verschiebenNachOben() {
        var d = deck("a", "b", "c")
        d.verschiebeSlides(von: [2], nach: 0)
        #expect(d.slides.map(\.id) == ["c", "a", "b"])
    }

    @Test func verschiebenMehrererSlides() {
        var d = deck("a", "b", "c", "d")
        d.verschiebeSlides(von: [0, 2], nach: 4)
        #expect(d.slides.map(\.id) == ["b", "d", "a", "c"])
    }

    @Test func eineSlideNachObenRuecken() {
        var d = deck("a", "b", "c")
        d.rueckeSlide("c", um: -1)
        #expect(d.slides.map(\.id) == ["a", "c", "b"])
    }

    @Test func rueckenUeberDenRandBleibtUnveraendert() {
        var d = deck("a", "b")
        d.rueckeSlide("a", um: -1)
        d.rueckeSlide("b", um: 1)
        #expect(d.slides.map(\.id) == ["a", "b"])
    }

    // MARK: Bearbeiten

    @Test func htmlAendernAktualisiertBefunde() {
        var d = deck("a")
        d.setzeHTML("<p>kein Titel</p>", fuer: "a")
        #expect(Regelwerk.standard.pruefe(d).map(\.regel) == [.folientitel])
        d.setzeHTML("<h2>Wieder da</h2>", fuer: "a")
        #expect(Regelwerk.standard.pruefe(d).isEmpty)
    }
}
