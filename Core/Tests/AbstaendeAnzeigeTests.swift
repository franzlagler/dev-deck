import Foundation
import Testing
@testable import DevDeckCore

/// Die Abstände im Theme-Editor werden sichtbar: drei Schemas im Stil der Klassen-Referenz (ADR 0051) mit den Maßen aus dem Theme.
@Suite("Anzeige der Abstände")
struct AbstaendeAnzeigeTests {
    private let t = Theme(name: "T", werte: ["space-slide": "96px", "space-block": "54px", "space-gap": "48px"])
    private var schemas: [AbstandsSchema] { TokenGruppe.abstaende.abstandsSchemas(fuer: t) }

    @Test func dreiSchemasFuerRandRhythmusUndSpalten() {
        #expect(schemas.map(\.titel) == ["Folienrand 96 px", "Blockabstand 54 px", "Spaltenabstand 48 px"])
        #expect(TokenGruppe.farben.abstandsSchemas(fuer: t).isEmpty)
        #expect(TokenGruppe.abstaende.musterfolien(fuer: t).isEmpty)
    }

    @Test func alleFlaechenLiegenInDerFolie() {
        for schema in schemas {
            for f in schema.schema.flaechen {
                #expect(f.x >= 0 && f.y >= 0 && f.x + f.breite <= 1.0001 && f.y + f.hoehe <= 1.0001, "\(schema.titel): \(f)")
            }
            for m in schema.masse { #expect((0...1).contains(m.x) && (0...1).contains(m.y), "\(schema.titel): \(m.text)") }
        }
    }

    /// Die Maßlinie hat das echte Verhältnis zur Folie: 96 von 1920 px Breite, 54 von 1080 px Höhe, 48 von 1920 px.
    @Test func dieMasslinieHatDasEchteVerhaeltnis() throws {
        let rand = try #require(schemas[0].schema.flaechen.first { $0.art == .strich && $0.hoehe == 0 })
        // Die Linie beginnt ein kleines Stück vor der Kante und endet knapp vor dem Inhaltsbereich.
        #expect(abs(rand.breite - (96.0 / 1920 - 0.008 - 0.008)) < 0.0001)
        let block = try #require(schemas[1].schema.flaechen.first { $0.art == .strich && $0.breite == 0 })
        #expect(abs(block.hoehe - 54.0 / 1080) < 0.0001)
        let spalte = try #require(schemas[2].schema.flaechen.first { $0.art == .strich && $0.hoehe == 0 })
        #expect(abs(spalte.breite - 48.0 / 1920) < 0.0001)
    }

    @Test func dieMasseFolgenDemTheme() {
        let anders = Theme(name: "T", werte: ["space-slide": "48px", "space-block": "24px", "space-gap": "32px"])
        let zahlen = TokenGruppe.abstaende.abstandsSchemas(fuer: anders).flatMap(\.masse).map(\.text)
        #expect(Set(zahlen) == ["48", "24", "32"])
    }

    @Test func einSehrSchmalerRandBekommtEinenHinweis() {
        #expect(Theme(name: "T", werte: ["space-slide": "24px"]).folienrandZuSchmal)
        #expect(!Theme(name: "T", werte: ["space-slide": "32px"]).folienrandZuSchmal)
        #expect(!Theme.standard.folienrandZuSchmal)
        #expect(Theme.mindestrand == 32)
    }
}
