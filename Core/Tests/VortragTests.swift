import Foundation
import Testing
@testable import DevDeckCore

@Suite("Speaker Notes")
struct SpeakerNotesTests {
    @Test func notizenWerdenAlsEigeneDateiGespeichert() throws {
        var slide = Slide(id: "a", html: "<h2>A</h2>")
        slide.notizen = "Erst die **Frage** stellen.\n\n- Beispiel zeigen"
        let deck = Deck(sprache: "de", slides: [slide, Slide(id: "b", html: "<h2>B</h2>")])
        let package = try deck.package()
        let dateien = package.fileWrappers?["slides"]?.fileWrappers ?? [:]
        #expect(dateien["a.notizen.md"]?.regularFileContents == Data(slide.notizen.utf8))
        #expect(dateien["b.notizen.md"] == nil)  // leere Notizen erzeugen keine Datei
        #expect(try Deck(package: package) == deck)
    }

    @Test func notizenSindKeinFolieninhalt() {
        var slide = Slide(id: "a", html: "<h2>A</h2>")
        slide.notizen = "# Überschrift in den Notizen\n### noch eine"
        #expect(Regelwerk.standard.pruefe(slide).isEmpty)
        let html = FolienGeruest.dokument(fuer: slide, in: Deck(sprache: "de", slides: [slide]))
        #expect(!html.contains("Überschrift in den Notizen"))
    }
}

@Suite("Agent-Werkzeuge für Notizen")
struct NotizenWerkzeugeTests {
    @Test func notizenLesenUndSchreiben() {
        var deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        var w = AgentWerkzeuge()
        let geschrieben = w.fuehreAus(name: "notizen_schreiben", eingabe: ["slide_id": "a", "notizen": "Langsam sprechen."], deck: &deck)
        #expect(!geschrieben.istFehler)
        #expect(geschrieben.protokoll == "Notizen zu Folie 1 geändert")
        #expect(deck.slides[0].notizen == "Langsam sprechen.")
        let gelesen = w.fuehreAus(name: "notizen_lesen", eingabe: ["slide_id": "a"], deck: &deck)
        #expect(gelesen.inhalt["notizen"]?.text == "Langsam sprechen.")
    }

    @Test func unbekannteSlide() {
        var deck = Deck(sprache: "de", slides: [])
        var w = AgentWerkzeuge()
        #expect(w.fuehreAus(name: "notizen_lesen", eingabe: ["slide_id": "x"], deck: &deck).istFehler)
    }
}

@Suite("Vortragsablauf")
struct VortragsablaufTests {
    /// Folie 1 ohne Schritte, Folie 2 mit zwei Code-Schritten, Folie 3 ohne.
    private let deck = Deck(sprache: "de", slides: [
        Slide(id: "a", html: "<h2>Start</h2>"),
        Slide(id: "b", html: "<h2>Code</h2><pre><code data-steps=\"1 | 2\">x\ny</code></pre>"),
        Slide(id: "c", html: "<h2>Ende</h2>"),
    ])

    @Test func weiterDurchlaeuftErstDieSchritte() {
        var v = Vortrag(deck: deck)
        #expect((v.folie, v.schritt) == (0, 0))
        v.weiter(); #expect((v.folie, v.schritt) == (1, 0))
        v.weiter(); #expect((v.folie, v.schritt) == (1, 1))
        v.weiter(); #expect((v.folie, v.schritt) == (1, 2))
        v.weiter(); #expect((v.folie, v.schritt) == (2, 0))
        v.weiter(); #expect((v.folie, v.schritt) == (2, 0))  // am Ende bleibt es stehen
    }

    @Test func zurueckZeigtVorherigeFolieImLetztenSchritt() {
        var v = Vortrag(deck: deck)
        v.springe(zuFolie: 3)
        v.zurueck(); #expect((v.folie, v.schritt) == (1, 2))
        v.zurueck(); #expect((v.folie, v.schritt) == (1, 1))
        v.zurueck(); #expect((v.folie, v.schritt) == (1, 0))
        v.zurueck(); #expect((v.folie, v.schritt) == (0, 0))
        v.zurueck(); #expect((v.folie, v.schritt) == (0, 0))
    }

    @Test func ersteLetzteUndSprung() {
        var v = Vortrag(deck: deck)
        v.letzte(); #expect((v.folie, v.schritt) == (2, 0))
        v.erste(); #expect((v.folie, v.schritt) == (0, 0))
        v.springe(zuFolie: 2); #expect((v.folie, v.schritt) == (1, 0))
        v.springe(zuFolie: 99); #expect(v.folie == 1)  // ungültige Nummer ändert nichts
    }

    @Test func ansagen() {
        var v = Vortrag(deck: deck)
        #expect(v.ansage == "Folie 1 von 3: Start")
        v.weiter(); v.weiter()
        #expect(v.ansage == "Schritt 1 von 2: Zeile 1")
        v.weiter(); v.weiter()
        #expect(v.ansage == "Folie 3 von 3: Ende")
    }

    @Test func naechsteFolie() {
        var v = Vortrag(deck: deck)
        #expect(v.naechsteFolie == 1)
        v.letzte()
        #expect(v.naechsteFolie == nil)
    }

    @Test func leeresDeck() {
        var v = Vortrag(deck: Deck(sprache: "de", slides: []))
        v.weiter(); v.zurueck()
        #expect(v.folie == 0)
        #expect(v.ansage == "Keine Folien")
    }

    @Test func offeneProblemeVorDemStart() {
        let mitProblemen = Deck(sprache: "de", slides: [
            Slide(id: "a", html: "<p>ohne Titel</p>"),
            Slide(id: "b", html: #"<h2>B</h2><img src="medien/fehlt.png" alt="x"><pre><code data-steps="9">x</code></pre>"#),
        ])
        #expect(Vortrag.offeneProbleme(in: mitProblemen) == 3)
        #expect(Vortrag.offeneProbleme(in: deck) == 0)
    }
}
