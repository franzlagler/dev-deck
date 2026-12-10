import Foundation
import Testing
@testable import DevDeckCore

@Suite("Agent context")
struct AgentKontextTests {
    private var deck: Deck {
        var d = Deck(sprache: "de", slides: [
            Slide(id: "titel", html: "<h2>Dev Deck</h2>"),
            Slide(id: "ohne", html: "<p>kein Titel</p>"),
        ])
        d.fuegeMediumHinzu(dateiname: "logo.png", daten: Data([1]))
        return d
    }

    @Test func kontextEnthaeltAuswahlFolienSpracheMedienUndBefunde() throws {
        let k = AgentKontext.nachricht(fuer: deck, ausgewaehlteSlide: "ohne")
        let json = try JSONWert.lies(k)
        #expect(json["ausgewaehlte_slide"]?["slide_id"]?.text == "ohne")
        #expect(json["ausgewaehlte_slide"]?["html"]?.text == "<p>kein Titel</p>")
        #expect(json["sprache"]?.text == "de")
        #expect(json["slides"]?.liste?.map { $0["slide_id"]?.text } == ["titel", "ohne"])
        #expect(json["medien"]?.liste?.first?["verweis"]?.text == "medien/logo.png")
        #expect(json["befunde"]?.liste?.first?["regel"]?.text == "folientitel")
    }

    @Test func kontextOhneAuswahl() throws {
        let json = try JSONWert.lies(AgentKontext.nachricht(fuer: deck, ausgewaehlteSlide: nil))
        #expect(json["ausgewaehlte_slide"] == .null)
    }

    @Test func systemPromptEnthaeltKernvorgaben() {
        let s = AgentKontext.systemPrompt
        #expect(s.contains("WCAG 2.1 AA"))
        #expect(s.contains("Code-Block"))          // code always appears as text
        #expect(s.contains("slide_ersetzen"))
        #expect(s.contains("Schreibkonflikt"))
        #expect(!s.contains("Template"))           // glossary: never „Template“
    }
}
