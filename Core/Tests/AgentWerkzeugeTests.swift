import Foundation
import Testing
@testable import DevDeckCore

@Suite("Agent-Werkzeuge")
struct AgentWerkzeugeTests {
    private func deck() -> Deck {
        Deck(sprache: "de", slides: [
            Slide(id: "a", html: "<h2>Erste</h2><p>Hallo</p>"),
            Slide(id: "b", html: "<h2>Zweite</h2><p>Welt</p>"),
        ])
    }

    private func fuehreAus(_ name: String, _ eingabe: JSONWert, _ deck: inout Deck,
                           _ werkzeuge: inout AgentWerkzeuge) -> WerkzeugErgebnis {
        werkzeuge.fuehreAus(name: name, eingabe: eingabe, deck: &deck)
    }

    // MARK: Lesen

    @Test func slideLesenLiefertHTMLUndBefunde() {
        var d = deck(); var w = AgentWerkzeuge()
        let e = fuehreAus("slide_lesen", ["slide_id": "a"], &d, &w)
        #expect(!e.istFehler)
        #expect(e.inhalt["html"]?.text == "<h2>Erste</h2><p>Hallo</p>")
        #expect(e.inhalt["nummer"]?.zahl == 1)
        #expect(e.inhalt["befunde"]?.liste?.isEmpty == true)
    }

    @Test func unbekannteSlideIstFehler() {
        var d = deck(); var w = AgentWerkzeuge()
        #expect(fuehreAus("slide_lesen", ["slide_id": "x"], &d, &w).istFehler)
    }

    @Test func unbekanntesWerkzeugIstFehler() {
        var d = deck(); var w = AgentWerkzeuge()
        #expect(fuehreAus("medium_loeschen", ["name": "a.png"], &d, &w).istFehler)
    }

    @Test func fehlendeEingabeIstFehler() {
        var d = deck(); var w = AgentWerkzeuge()
        #expect(fuehreAus("slide_lesen", [:], &d, &w).istFehler)
        #expect(fuehreAus("slide_lesen", ["slide_id": 3], &d, &w).istFehler)
    }

    // MARK: Anlegen

    @Test func slideAnlegenNachBezug() {
        var d = deck(); var w = AgentWerkzeuge()
        let e = fuehreAus("slide_anlegen", ["nach_slide_id": "a", "html": "<h2>Neu</h2>"], &d, &w)
        #expect(!e.istFehler)
        #expect(d.slides.count == 3)
        #expect(d.slides[1].html == "<h2>Neu</h2>")
        #expect(e.inhalt["slide_id"]?.text == d.slides[1].id)
        #expect(e.protokoll == "Folie 2 angelegt")
    }

    @Test func slideMitBefundWirdNichtAngelegt() {
        var d = deck(); var w = AgentWerkzeuge()
        let e = fuehreAus("slide_anlegen", ["html": "<p>ohne Titel</p>"], &d, &w)
        #expect(e.istFehler)
        #expect(d.slides.count == 2)
        #expect(e.inhalt["befunde"]?.liste?.count == 1)
    }

    @Test func slideMitVerweisfehlerWirdNichtAngelegt() {
        var d = deck(); var w = AgentWerkzeuge()
        let e = fuehreAus("slide_anlegen", ["html": #"<h2>T</h2><img src="medien/fehlt.png" alt="X">"#], &d, &w)
        #expect(e.istFehler)
        #expect(e.inhalt["verweisfehler"]?.liste?.count == 1)
        #expect(d.slides.count == 2)
    }

    // MARK: Ersetzen

    @Test func ersetzenAendertNurDieTextstelle() {
        var d = deck(); var w = AgentWerkzeuge()
        _ = fuehreAus("slide_lesen", ["slide_id": "a"], &d, &w)
        let e = fuehreAus("slide_ersetzen", ["slide_id": "a", "alt": "Hallo", "neu": "Servus"], &d, &w)
        #expect(!e.istFehler)
        #expect(d.slides[0].html == "<h2>Erste</h2><p>Servus</p>")
        #expect(e.protokoll == "Folie 1 geändert")
    }

    @Test func ersetzenOhneVorherigesLesenIstFehler() {
        var d = deck(); var w = AgentWerkzeuge()
        let e = fuehreAus("slide_ersetzen", ["slide_id": "a", "alt": "Hallo", "neu": "Servus"], &d, &w)
        #expect(e.istFehler)
        #expect(d.slides[0].html.contains("Hallo"))
    }

    @Test func ersetzenBewahrtGleichzeitigeAenderungAnAndererStelle() {
        var d = deck(); var w = AgentWerkzeuge()
        _ = fuehreAus("slide_lesen", ["slide_id": "a"], &d, &w)
        d.setzeHTML("<h2>Vom Nutzer</h2><p>Hallo</p>", fuer: "a")   // Nutzer tippt parallel
        let e = fuehreAus("slide_ersetzen", ["slide_id": "a", "alt": "Hallo", "neu": "Servus"], &d, &w)
        #expect(!e.istFehler)
        #expect(d.slides[0].html == "<h2>Vom Nutzer</h2><p>Servus</p>")
    }

    @Test func ersetzenEinerVomNutzerGeaendertenStelleIstSchreibkonflikt() {
        var d = deck(); var w = AgentWerkzeuge()
        _ = fuehreAus("slide_lesen", ["slide_id": "a"], &d, &w)
        d.setzeHTML("<h2>Erste</h2><p>Grüß Gott</p>", fuer: "a")
        let e = fuehreAus("slide_ersetzen", ["slide_id": "a", "alt": "Hallo", "neu": "Servus"], &d, &w)
        #expect(e.istFehler)
        #expect(e.inhalt["fehler"]?.text == "schreibkonflikt")
        #expect(e.protokoll == "Schreibkonflikt bei Folie 1, lese neu")
        #expect(d.slides[0].html == "<h2>Erste</h2><p>Grüß Gott</p>")
    }

    @Test func mehrdeutigeTextstelleIstFehler() {
        var d = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>T</h2><p>x</p><p>x</p>")])
        var w = AgentWerkzeuge()
        _ = fuehreAus("slide_lesen", ["slide_id": "a"], &d, &w)
        let e = fuehreAus("slide_ersetzen", ["slide_id": "a", "alt": "<p>x</p>", "neu": "<p>y</p>"], &d, &w)
        #expect(e.istFehler)
        #expect(d.slides[0].html == "<h2>T</h2><p>x</p><p>x</p>")
    }

    @Test func ersetzenMitBefundWirdAbgelehnt() {
        var d = deck(); var w = AgentWerkzeuge()
        _ = fuehreAus("slide_lesen", ["slide_id": "a"], &d, &w)
        let e = fuehreAus("slide_ersetzen", ["slide_id": "a", "alt": "<h2>Erste</h2>", "neu": ""], &d, &w)
        #expect(e.istFehler)
        #expect(d.slides[0].html.contains("<h2>Erste</h2>"))
    }

    // MARK: Komplett schreiben

    @Test func schreibenNachLesenIstErlaubt() {
        var d = deck(); var w = AgentWerkzeuge()
        _ = fuehreAus("slide_lesen", ["slide_id": "b"], &d, &w)
        let e = fuehreAus("slide_schreiben", ["slide_id": "b", "html": "<h2>Neu</h2>"], &d, &w)
        #expect(!e.istFehler)
        #expect(d.slides[1].html == "<h2>Neu</h2>")
    }

    @Test func schreibenOhneLesenIstFehler() {
        var d = deck(); var w = AgentWerkzeuge()
        #expect(fuehreAus("slide_schreiben", ["slide_id": "b", "html": "<h2>Neu</h2>"], &d, &w).istFehler)
        #expect(d.slides[1].html == "<h2>Zweite</h2><p>Welt</p>")
    }

    @Test func schreibenNachNutzerAenderungIstSchreibkonflikt() {
        var d = deck(); var w = AgentWerkzeuge()
        _ = fuehreAus("slide_lesen", ["slide_id": "b"], &d, &w)
        d.setzeHTML("<h2>Zweite</h2><p>Vom Nutzer</p>", fuer: "b")
        let e = fuehreAus("slide_schreiben", ["slide_id": "b", "html": "<h2>Neu</h2>"], &d, &w)
        #expect(e.istFehler)
        #expect(e.inhalt["fehler"]?.text == "schreibkonflikt")
        #expect(d.slides[1].html == "<h2>Zweite</h2><p>Vom Nutzer</p>")
    }

    @Test func eigeneAenderungZaehltAlsGelesen() {
        var d = deck(); var w = AgentWerkzeuge()
        _ = fuehreAus("slide_lesen", ["slide_id": "a"], &d, &w)
        _ = fuehreAus("slide_ersetzen", ["slide_id": "a", "alt": "Hallo", "neu": "Servus"], &d, &w)
        #expect(!fuehreAus("slide_schreiben", ["slide_id": "a", "html": "<h2>X</h2>"], &d, &w).istFehler)
    }

    @Test func angelegteSlideGiltAlsGelesen() {
        var d = deck(); var w = AgentWerkzeuge()
        let id = fuehreAus("slide_anlegen", ["html": "<h2>Neu</h2>"], &d, &w).inhalt["slide_id"]!.text!
        #expect(!fuehreAus("slide_ersetzen", ["slide_id": .text(id), "alt": "Neu", "neu": "Frisch"], &d, &w).istFehler)
    }

    // MARK: Struktur

    @Test func anordnenErwartetVollstaendigePermutation() {
        var d = deck(); var w = AgentWerkzeuge()
        #expect(fuehreAus("slides_anordnen", ["slide_ids": ["b", "a"]], &d, &w).istFehler == false)
        #expect(d.slides.map(\.id) == ["b", "a"])
        #expect(fuehreAus("slides_anordnen", ["slide_ids": ["a"]], &d, &w).istFehler)
        #expect(fuehreAus("slides_anordnen", ["slide_ids": ["a", "a"]], &d, &w).istFehler)
        #expect(d.slides.map(\.id) == ["b", "a"])
    }

    @Test func loeschenEntferntSlide() {
        var d = deck(); var w = AgentWerkzeuge()
        let e = fuehreAus("slide_loeschen", ["slide_id": "a"], &d, &w)
        #expect(!e.istFehler)
        #expect(d.slides.map(\.id) == ["b"])
        #expect(e.protokoll == "Folie 1 „Erste“ gelöscht")
    }

    @Test func spracheSetzenNurGueltig() {
        var d = deck(); var w = AgentWerkzeuge()
        #expect(!fuehreAus("sprache_setzen", ["sprache": "en"], &d, &w).istFehler)
        #expect(d.sprache == "en")
        #expect(fuehreAus("sprache_setzen", ["sprache": "Englisch"], &d, &w).istFehler)
        #expect(d.sprache == "en")
    }

    @Test func medienAuflisten() {
        var d = deck(); var w = AgentWerkzeuge()
        d.fuegeMediumHinzu(dateiname: "logo.png", daten: Data([1]))
        let e = fuehreAus("medien_auflisten", [:], &d, &w)
        #expect(e.inhalt["medien"]?.liste?.first?["verweis"]?.text == "medien/logo.png")
    }

    @Test func mediumEntfernenGibtEsNicht() {
        #expect(!AgentWerkzeuge.definitionen.contains { $0["name"]?.text?.contains("medi") == true
            && $0["name"]?.text != "medien_auflisten" })
    }

    // MARK: Definitionen

    @Test func jedesWerkzeugHatGueltigeDefinition() {
        for d in AgentWerkzeuge.definitionen {
            #expect(d["name"]?.text?.isEmpty == false)
            #expect(d["description"]?.text?.isEmpty == false)
            #expect(d["input_schema"]?["type"]?.text == "object")
            #expect(d["eager_input_streaming"]?.bool == true)
        }
    }
}

@Suite("Agent-Werkzeuge und Code-Schritte")
struct AgentSchrittTests {
    @Test func schrittfehlerSperrtAgentAenderung() {
        var deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        var w = AgentWerkzeuge()
        let e = w.fuehreAus(name: "slide_anlegen",
                            eingabe: ["html": #"<h2>T</h2><pre><code data-steps="5">x</code></pre>"#], deck: &deck)
        #expect(e.istFehler)
        #expect(e.inhalt["schrittfehler"]?.liste?.count == 1)
        #expect(deck.slides.count == 1)
    }

    @Test func gueltigeSchritteSindErlaubt() {
        var deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        var w = AgentWerkzeuge()
        let e = w.fuehreAus(name: "slide_anlegen",
                            eingabe: ["html": "<h2>T</h2><pre><code data-steps=\"1 | 2\">x\ny</code></pre>"], deck: &deck)
        #expect(!e.istFehler)
    }
}
