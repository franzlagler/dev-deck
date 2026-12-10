import Foundation
import Testing
@testable import DevDeckCore

/// The spacing values in the Theme editor become visible: three diagrams in the style of the class reference (ADR 0051) with the dimensions from the Theme.
@Suite("Display of spacing")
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

    /// The dimension line has the true proportion to the slide: 96 of 1920 px width, 54 of 1080 px height, 48 of 1920 px.
    @Test func dieMasslinieHatDasEchteVerhaeltnis() throws {
        let rand = try #require(schemas[0].schema.flaechen.first { $0.art == .strich && $0.hoehe == 0 })
        // The line starts a little before the edge and ends just before the content area.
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
