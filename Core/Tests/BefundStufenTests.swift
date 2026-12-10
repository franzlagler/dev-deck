import Foundation
import Testing
@testable import DevDeckCore

/// Verstoß (nachgewiesen) und „Hinweis“ (die App kann es nicht sicher beurteilen) – ADR 0031.
@Suite("Befund-Stufen")
struct BefundStufenTests {
    /// Titelfolie auf einem Bild, halb schwarz, halb weiß, ohne Schleier: Regel „Text auf Bild“ schlägt an.
    private func bildDeck(html: String = "<hgroup><h2>Titel</h2><p>Untertitel</p></hgroup>") -> Deck {
        var s = Slide(id: "a", html: html, hintergrund: .bild("foto.png"), folienart: .titelfolie)
        s.bildAbschwaechen = false
        return Deck(sprache: "de", slides: [s], medien: ["foto.png": BildUndTextTests.bild(links: 0, rechts: 1)])
    }

    private func ohneTitel() -> Deck {
        Deck(sprache: "de", slides: [Slide(id: "b", html: "<p>ohne Titel</p>")])
    }

    @Test func nachgewiesenesIstEinVerstoss() {
        let befunde = Regelwerk.standard.pruefe(ohneTitel())
        #expect(!befunde.isEmpty)
        #expect(befunde.allSatisfy { $0.stufe == .verstoss })
    }

    @Test func textAufBildIstZuPruefen() {
        let befunde = Regelwerk.standard.pruefe(bildDeck()).filter { $0.regel == .textAufBild }
        #expect(befunde.count == 1)
        #expect(befunde.first?.stufe == .zuPruefen)
    }

    @Test func nameUndKennungDerStufen() {
        #expect(Befund.Stufe.verstoss.name == "Verstoß")
        #expect(Befund.Stufe.zuPruefen.name == "Hinweis")
        #expect(Befund.Stufe.zuPruefen.symbol == "exclamationmark.triangle.fill")
        #expect(Befund.Stufe.verstoss.symbol == "xmark.octagon.fill")
        let en = Lokalisierung.$ueberschrieben.withValue("en") { Befund.Stufe.allCases.map(\.name) }
        #expect(en == ["Violation", "Notice"])
    }

    // MARK: Warnung vor Präsentieren und Export

    @Test func zuPruefenLoestKeineWarnungAus() {
        #expect(Vortrag.offeneProbleme(in: bildDeck()) == 0)
        #expect(Vortrag.offeneProbleme(in: ohneTitel()) > 0)
    }

    @Test func zaehlerMitFertigenBefundenSindGleich() {
        // Die App rechnet die Befunde einmal (zwischengespeichert) und zählt daraus, statt bei jedem Neuaufbau neu zu prüfen.
        for deck in [bildDeck(), ohneTitel()] {
            let befunde = Regelwerk.standard.pruefe(deck)
            #expect(Vortrag.offeneProbleme(in: deck, befunde: befunde) == Vortrag.offeneProbleme(in: deck))
            #expect(Vortrag.zuPruefen(befunde: befunde) == Vortrag.zuPruefen(in: deck))
        }
    }

    @Test func zuPruefenWirdTrotzdemGezaehlt() {
        #expect(Vortrag.zuPruefen(in: bildDeck()) == 1)
        #expect(Vortrag.zuPruefen(in: ohneTitel()) == 0)
    }

    // MARK: Agent

    @Test func agentWirdNurVonVerstoessenGesperrt() {
        var d = bildDeck(html: "<hgroup><h2>Titel</h2><p>Untertitel</p></hgroup><p>Hallo</p>")
        var w = AgentWerkzeuge()
        _ = w.fuehreAus(name: "slide_lesen", eingabe: ["slide_id": "a"], deck: &d)
        let e = w.fuehreAus(name: "slide_ersetzen", eingabe: ["slide_id": "a", "alt": "Hallo", "neu": "Hi"], deck: &d)
        #expect(!e.istFehler)
        #expect(d.slides[0].html.contains("Hi"))
    }

    @Test func agentSiehtDieStufeImBefund() {
        var d = bildDeck()
        var w = AgentWerkzeuge()
        let e = w.fuehreAus(name: "slide_lesen", eingabe: ["slide_id": "a"], deck: &d)
        let befund = e.inhalt["befunde"]?.liste?.first
        #expect(befund?["stufe"]?.text == "zu_pruefen")
        #expect(e.inhalt["zu_pruefen"]?.zahl == 1)
        #expect(e.inhalt["verstoesse"]?.zahl == 0)
    }

    @Test func ueberblickZaehltGetrennt() {
        var d = bildDeck()
        var w = AgentWerkzeuge()
        let e = w.fuehreAus(name: "deck_ueberblick", eingabe: [:], deck: &d)
        let slide = e.inhalt["slides"]?.liste?.first
        #expect(slide?["verstoesse"]?.zahl == 0)
        #expect(slide?["zu_pruefen"]?.zahl == 1)
    }

    @Test func agentWeissWasZuPruefenBedeutet() {
        let text = AgentKontext.systemPrompt
        #expect(text.contains("zu_pruefen"))
        #expect(text.contains("sperrt nicht"))
    }
}
