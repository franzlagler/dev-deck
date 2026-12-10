import Foundation
import Testing
@testable import DevDeckCore

/// The agent sees more than the users: all check rules plus writing aids that apply only to it (ADR 0033).
@Suite("Agent tool regeln_lesen")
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
        // The background covers area (violation) as well as gradient and image (notice); „Text auf Bild“ is internal.
        let hintergrund = regeln.first { $0["kennung"]?.text == RegelID.hintergrund.rawValue }
        #expect(hintergrund?["stufen"]?.liste?.map(\.text) == ["verstoss", "zu_pruefen"])
        #expect(!regeln.contains { $0["kennung"]?.text == RegelID.textAufBild.rawValue })
        // Rules for self-checking are included too, without a level.
        let selbst = regeln.filter { $0["pruefart"]?.text == "selbst" }
        #expect(!selbst.isEmpty && selbst.allSatisfy { $0["stufen"]?.liste?.isEmpty == true })
    }

    @Test func liefertSchreibhilfenNurFuerDenAgent() {
        let hilfen = lies().inhalt["schreibhilfen"]?.liste ?? []
        #expect(hilfen.count >= 5)
        for h in hilfen { #expect(h["titel"]?.text?.isEmpty == false && h["text"]?.text?.isEmpty == false) }
        // Users see only check rules: writing aids have no number and are not in RegelID.
        #expect(hilfen.allSatisfy { $0["nummer"] == nil })
        #expect(AgentSchreibhilfen.alle.count == hilfen.count)
    }

    @Test func istDefiniertUndImPromptErwaehnt() {
        #expect(AgentWerkzeuge.definitionen.contains { $0["name"]?.text == "regeln_lesen" })
        #expect(AgentKontext.systemPrompt.contains("regeln_lesen"))
    }
}
