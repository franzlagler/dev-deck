import Foundation
import Testing
@testable import DevDeckCore

/// Was der Agent darf, stuft der Nutzer in den Einstellungen ein: nur lesen, bearbeiten oder auch löschen.
@Suite("Rechte des Agenten")
struct AgentRechteTests {
    private func deck() -> Deck { Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>"), Slide(id: "b", html: "<h2>B</h2>")]) }

    @Test func stufenSindGeordnet() {
        #expect(AgentRechte.lesen < .bearbeiten && AgentRechte.bearbeiten < .loeschen)
        #expect(AgentRechte.allCases == [.lesen, .bearbeiten, .loeschen])
    }

    @Test func jedesWerkzeugHatEineStufe() {
        for definition in AgentWerkzeuge.definitionen {
            let name = definition["name"]?.text ?? ""
            #expect(AgentRechte.benoetigt(werkzeug: name) != nil, "\(name)")
        }
    }

    @Test func nurLesenSperrtAlleAenderungen() {
        var d = deck(); var w = AgentWerkzeuge()
        let vorher = d
        for (name, eingabe) in [("slide_loeschen", ["slide_id": "a"]), ("sprache_setzen", ["sprache": "en"]),
                                ("notizen_schreiben", ["slide_id": "a", "notizen": "x"])] as [(String, JSONWert)] {
            let e = w.fuehreAus(name: name, eingabe: eingabe, deck: &d, rechte: .lesen)
            #expect(e.istFehler && e.inhalt["fehler"]?.text == "nicht_erlaubt", "\(name)")
        }
        #expect(d == vorher)
        // Lesen geht.
        #expect(!w.fuehreAus(name: "slide_lesen", eingabe: ["slide_id": "a"], deck: &d, rechte: .lesen).istFehler)
    }

    @Test func bearbeitenErlaubtKeinLoeschen() {
        var d = deck(); var w = AgentWerkzeuge()
        let e = w.fuehreAus(name: "slide_loeschen", eingabe: ["slide_id": "a"], deck: &d, rechte: .bearbeiten)
        #expect(e.istFehler && e.inhalt["fehler"]?.text == "nicht_erlaubt")
        #expect(d.slides.count == 2)
        #expect(e.inhalt["meldung"]?.text?.lowercased().contains("löschen") == true)
        // Bearbeiten selbst geht.
        #expect(!w.fuehreAus(name: "sprache_setzen", eingabe: ["sprache": "en"], deck: &d, rechte: .bearbeiten).istFehler)
        #expect(d.sprache == "en")
    }

    @Test func loeschenErlaubtAlles() {
        var d = deck(); var w = AgentWerkzeuge()
        #expect(!w.fuehreAus(name: "slide_loeschen", eingabe: ["slide_id": "a"], deck: &d, rechte: .loeschen).istFehler)
        #expect(d.slides.count == 1)
    }

    @Test func ohneAngabeGiltVoll() {
        // Die Fachlogik selbst ist nicht eingeschränkt; die App reicht die Einstellung des Nutzers durch.
        var d = deck(); var w = AgentWerkzeuge()
        #expect(!w.fuehreAus(name: "slide_loeschen", eingabe: ["slide_id": "a"], deck: &d).istFehler)
    }
}
