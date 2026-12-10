import Foundation
import Testing
@testable import DevDeckCore

/// Tokens sind intern (ADR 0019): Die Oberfläche nennt sie mit Titel und Beschreibung, nie mit ihrem Namen.
@Suite("Titel der Tokens")
struct TokenTitelTests {
    @Test func jederTokenHatEinenTitel() {
        for token in TokenSchema.tokens {
            #expect(TokenSchema.titel[token.name] != nil, "\(token.name)")
            #expect(token.titelText != token.beschreibungText, "\(token.name)")
            #expect(!token.titelText.contains("--"), "\(token.name)")
        }
        let titel = TokenSchema.tokens.map(\.titelText)
        #expect(Set(titel).count == titel.count)
    }

    @Test func kontrastBefundNenntTitel() {
        let theme = Theme(name: "T", werte: ["color-text": "#bbbbbb"])
        let meldungen = Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [], theme: theme)).map(\.meldung)
        #expect(meldungen.contains { $0.hasPrefix("Theme: Text auf Hintergrund hat nur") })
        #expect(!meldungen.contains { $0.contains("--") })
    }

    @Test func festeFarbenVerweisenAufKlassen() {
        let befund = Regelwerk.standard.pruefe(Slide(id: "a", html: #"<h2>T</h2><p style="color: #ff0000">x</p>"#))
        #expect(befund.count == 1)
        #expect(!befund[0].meldung.contains("var(--"))
        #expect(befund[0].meldung.contains("muted"))
    }
}
