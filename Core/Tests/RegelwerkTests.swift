import Testing
@testable import DevDeckCore

@Suite("Regel „Folientitel“ – genau ein Folientitel")
struct FolientitelRegelTests {
    let regelwerk = Regelwerk.standard

    @Test func slideMitEinemFolientitelHatKeinenBefund() {
        let slide = Slide(id: "s1", html: "<h2>Willkommen</h2><p>Text</p>")
        #expect(regelwerk.pruefe(slide).isEmpty)
    }

    @Test func slideOhneFolientitelHatBefund() {
        let slide = Slide(id: "s1", html: "<p>Nur Text</p>")
        let befunde = regelwerk.pruefe(slide)
        #expect(befunde.count == 1)
        #expect(befunde.first?.regel == .folientitel)
        #expect(befunde.first?.slideID == "s1")
    }

    @Test func slideMitZweiFolientitelnHatBefund() {
        let slide = Slide(id: "s1", html: "<h2>Eins</h2><h2>Zwei</h2>")
        #expect(regelwerk.pruefe(slide).map(\.regel) == [.folientitel])
    }

    @Test func leererFolientitelZaehltNicht() {
        let slide = Slide(id: "s1", html: "<h2>   </h2>")
        #expect(regelwerk.pruefe(slide).map(\.regel) == [.folientitel])
    }

    @Test func folientitelWirdAusgelesen() {
        let slide = Slide(id: "s1", html: "<h2>  Async <code>await</code> </h2>")
        #expect(slide.folientitel == "Async await")
    }

    @Test func fehlenderFolientitelIstNil() {
        #expect(Slide(id: "s1", html: "<p>x</p>").folientitel == nil)
    }
}
