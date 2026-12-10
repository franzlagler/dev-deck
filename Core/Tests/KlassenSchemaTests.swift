import Foundation
import Testing
@testable import DevDeckCore

/// Abstrakte Vorschau aller Klassen in der Klassen-Referenz (ADR 0051): ein Schema statt einer Folie im Theme.
@Suite("Schemata der Klassen")
struct KlassenSchemaTests {
    @Test func jedeKlasseDesKatalogsHatEinSchema() {
        let namen = Klassen.katalog.map(\.name)
        #expect(namen.count > 30)
        for name in namen { #expect(Klassen.schema(fuer: name) != nil, "\(name)") }
        #expect(Klassen.schema(fuer: "gibt-es-nicht") == nil)
    }

    @Test func flaechenLiegenInnerhalbDerFolie() throws {
        for eintrag in Klassen.katalog {
            let schema = try #require(Klassen.schema(fuer: eintrag.name))
            #expect(!schema.flaechen.isEmpty, "\(eintrag.name)")
            for f in schema.flaechen {
                let x0 = min(f.x, f.x + f.breite), x1 = max(f.x, f.x + f.breite)
                let y0 = min(f.y, f.y + f.hoehe), y1 = max(f.y, f.y + f.hoehe)
                #expect(x0 >= -0.0001 && y0 >= -0.0001 && x1 <= 1.0001 && y1 <= 1.0001, "\(eintrag.name)")
                switch f.form {
                case .linie, .pfeil: #expect(f.breite != 0 || f.hoehe != 0, "\(eintrag.name)")
                default: #expect(f.breite > 0 && f.hoehe > 0, "\(eintrag.name)")
                }
            }
            // Jedes Schema hebt hervor, was die Klasse bewirkt.
            #expect(schema.flaechen.contains { $0.art.hervorgehoben }, "\(eintrag.name)")
        }
    }

    @Test func spaltenSindGleichOderImVerhaeltnis() throws {
        func spalten(_ name: String) throws -> [Double] {
            try #require(Klassen.schema(fuer: name)).flaechen.filter { $0.art == .betont }.map(\.breite)
        }
        let gleich = try spalten("columns")
        #expect(gleich.count == 2 && abs(gleich[0] - gleich[1]) < 0.01)
        let eins = try spalten("columns-2-1"), zwei = try spalten("columns-1-2")
        #expect(eins.count == 2 && eins[0] > 2 * eins[1] - 0.1)
        #expect(zwei.count == 2 && zwei[1] > 2 * zwei[0] - 0.1)
    }

    @Test func pushKlassenSitzenAnDerRichtigenSeite() throws {
        func betont(_ name: String) throws -> KlassenSchema.Flaeche {
            try #require(Klassen.schema(fuer: name)).flaechen.first { $0.art == .betont }!
        }
        let links = try betont("push-left"), mitte = try betont("push-center"), rechts = try betont("push-right"), unten = try betont("push-bottom")
        #expect(links.x < mitte.x && mitte.x < rechts.x)
        #expect(abs(mitte.x - (1 - mitte.x - mitte.breite)) < 0.01)
        #expect(unten.y > 0.5 && unten.y + unten.hoehe > 0.7)
        let ziel = try #require(Klassen.schema(fuer: "push-bottom")).flaechen.first { $0.art == .ziel }
        #expect(ziel != nil && ziel!.y > 0.5)
    }

    @Test func pushMiddleSitztInDerMitteUnterDemTitel() throws {
        let mitte = try #require(Klassen.schema(fuer: "push-middle")).flaechen.first { $0.art == .betont }!
        let titelUnten = 0.2
        let rest = (1 - titelUnten)
        // Oben und unten bleibt gleich viel Platz, bezogen auf den Raum unter dem Titel.
        #expect(abs((mitte.y - titelUnten) - (1 - mitte.y - mitte.hoehe)) < 0.06 * rest)
    }

    @Test func groessenWachsenMitDerStufe() throws {
        let stufen = Groessenstufe.allCases.map(\.klasse)
        let hoehen = try stufen.map { name in try #require(Klassen.schema(fuer: name)).flaechen.first { $0.art == .betont }!.hoehe }
        #expect(hoehen == hoehen.sorted() && Set(hoehen).count == hoehen.count)
    }

    @Test func bausteineZeigenIhreStruktur() throws {
        func zahl(_ name: String, _ art: (KlassenSchema.Flaeche) -> Bool) throws -> Int {
            try #require(Klassen.schema(fuer: name)).flaechen.filter(art).count
        }
        let kasten: (KlassenSchema.Flaeche) -> Bool = { $0.art == .kasten }
        let pfeile: (KlassenSchema.Flaeche) -> Bool = { $0.form == .pfeil }
        // Ablauf: drei Kästen mit Pfeilen, Gruppe ohne; Kreislauf mit Rückweg.
        #expect(try zahl("flow-horizontal", kasten) == 3 && zahl("flow-horizontal", pfeile) == 2)
        #expect(try zahl("flow-vertical", kasten) == 3 && zahl("flow-vertical", pfeile) == 2)
        #expect(try zahl("group-horizontal", kasten) == 3 && zahl("group-horizontal", pfeile) == 0)
        #expect(try zahl("group-vertical", kasten) == 3 && zahl("group-vertical", pfeile) == 0)
        #expect(try zahl("cycle", pfeile) > 2)
        // Pyramide: Ebenen werden nach unten breiter.
        let ebenen = try #require(Klassen.schema(fuer: "pyramid")).flaechen.filter(kasten).sorted { $0.y < $1.y }.map(\.breite)
        #expect(ebenen == ebenen.sorted() && Set(ebenen).count == ebenen.count)
        // Matrix: 2×2 Zellen; Diagramme: Donut aus Ringstücken, Balken als Flächen.
        #expect(try zahl("matrix", kasten) == 4)
        #expect(try zahl("chart-donut", { if case .ring = $0.form { true } else { false } }) == 3)
        #expect(try zahl("chart-bar", { $0.art == .betont }) == 4)
    }

    @Test func calloutsHabenFarbeJeVariante() throws {
        let tone: [(String, KlassenSchema.Ton)] = [("callout-info", .info), ("callout-success", .erfolg), ("callout-warning", .warnung), ("callout-error", .fehler)]
        for (name, ton) in tone {
            let schema = try #require(Klassen.schema(fuer: name))
            #expect(schema.flaechen.contains { $0.art == .hinweis(ton) }, "\(name)")
            #expect(schema.flaechen.contains { $0.art == .streifen(ton) }, "\(name)")
        }
    }

    @Test func unsichtbarUndGedaempft() throws {
        #expect(try #require(Klassen.schema(fuer: "visually-hidden")).flaechen.contains { $0.art == .unsichtbar })
        #expect(try #require(Klassen.schema(fuer: "muted")).flaechen.contains { $0.art == .gedaempft })
    }
}
