import Foundation
import Testing
@testable import DevDeckCore

/// Der Agent sieht mehr als die Nutzer: alle Prüfregeln und dazu Schreibhilfen, die nur für ihn gelten (ADR 0033).
@Suite("Agent-Werkzeug regeln_lesen")
struct AgentRegelnTests {
    private func lies() -> WerkzeugErgebnis {
        var deck = Deck(sprache: "de", slides: [])
        var w = AgentWerkzeuge()
        return w.fuehreAus(name: "regeln_lesen", eingabe: [:], deck: &deck)
    }

    @Test func liefertAllePruefregelnMitWCAG() {
        let e = lies()
        #expect(!e.istFehler)
        let regeln = e.inhalt["pruefregeln"]?.liste ?? []
        #expect(regeln.map { $0["kennung"]?.text } == Regelkatalog.alle.map(\.kennung))
        let alt = regeln.first { $0["kennung"]?.text == RegelID.textalternative.rawValue }
        #expect(alt?["stufen"]?.liste?.map(\.text) == ["verstoss"])
        #expect(alt?["pruefart"]?.text == "automatisch")
        #expect(alt?["wcag"]?.liste?.first?["nummer"]?.text == "1.1.1")
        #expect(alt?["behebung"]?.text?.isEmpty == false)
        // Der Hintergrund umfasst Fläche (Verstoß) sowie Verlauf und Bild (Hinweis); „Text auf Bild“ ist intern.
        let hintergrund = regeln.first { $0["kennung"]?.text == RegelID.hintergrund.rawValue }
        #expect(hintergrund?["stufen"]?.liste?.map(\.text) == ["verstoss", "zu_pruefen"])
        #expect(!regeln.contains { $0["kennung"]?.text == RegelID.textAufBild.rawValue })
        // Regeln zum Selbstprüfen stehen auch dabei, ohne Stufe.
        let selbst = regeln.filter { $0["pruefart"]?.text == "selbst" }
        #expect(!selbst.isEmpty && selbst.allSatisfy { $0["stufen"]?.liste?.isEmpty == true })
    }

    @Test func liefertSchreibhilfenNurFuerDenAgent() {
        let hilfen = lies().inhalt["schreibhilfen"]?.liste ?? []
        #expect(hilfen.count >= 5)
        for h in hilfen { #expect(h["titel"]?.text?.isEmpty == false && h["text"]?.text?.isEmpty == false) }
        // Die Nutzer sehen nur Prüfregeln: Schreibhilfen haben keine Nummer und stehen nicht in RegelID.
        #expect(hilfen.allSatisfy { $0["nummer"] == nil })
        #expect(AgentSchreibhilfen.alle.count == hilfen.count)
    }

    @Test func istDefiniertUndImPromptErwaehnt() {
        #expect(AgentWerkzeuge.definitionen.contains { $0["name"]?.text == "regeln_lesen" })
        #expect(AgentKontext.systemPrompt.contains("regeln_lesen"))
    }
}
