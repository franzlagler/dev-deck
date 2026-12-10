import Foundation
import Testing
@testable import DevDeckCore

@Suite("Befundeübersicht")
struct BefundeuebersichtTests {
    private let deck = Deck(sprache: "de", slides: [
        Slide(id: "a", html: "<h2>Eins</h2>"),
        Slide(id: "b", html: "<h2>Zwei</h2>"),
        Slide(id: "c", html: "<p>Ohne Titel</p>"),
    ])

    private func befund(_ id: Slide.ID?, _ stufe: Befund.Stufe = .verstoss) -> Befund {
        Befund(regel: .textalternative, slideID: id, meldung: "m", stufe: stufe)
    }

    @Test func zaehltJeFolieUndNurFolienMitBefunden() {
        let uebersicht = Befundeuebersicht(deck: deck, befunde: [befund("c"), befund("a"), befund("a", .zuPruefen), befund("c")])
        #expect(uebersicht.folien.map(\.slideID) == ["a", "c"])
        #expect(uebersicht.folien[0].nummer == 1 && uebersicht.folien[0].titel == "Eins")
        #expect(uebersicht.folien[0].verstoesse == 1 && uebersicht.folien[0].zuPruefen == 1)
        #expect(uebersicht.folien[1].nummer == 3 && uebersicht.folien[1].titel == nil)
        #expect(uebersicht.folien[1].verstoesse == 2)
    }

    @Test func summenUndDeckBefunde() {
        let uebersicht = Befundeuebersicht(deck: deck, befunde: [befund("a"), befund(nil, .zuPruefen), befund("b", .zuPruefen)])
        #expect(uebersicht.verstoesse == 1)
        #expect(uebersicht.zuPruefen == 2)
        #expect(uebersicht.folienMitBefunden == 2)
        #expect(uebersicht.folienGesamt == 3)
        #expect(uebersicht.deck.count == 1)
        #expect(uebersicht.folien.count == 2)
    }

    @Test func leerOhneBefunde() {
        let uebersicht = Befundeuebersicht(deck: deck, befunde: [])
        #expect(uebersicht.istLeer)
    }
}
