import Foundation
import Testing
@testable import DevDeckCore

@Suite("Theme-Bibliothek")
struct ThemeBibliothekTests {
    @Test func standardIstImmerDaUndUnveraenderlich() {
        var b = ThemeBibliothek()
        // „Hell“ carries the identifier of the former „Standard“ (ADR 0025).
        #expect(b.alle.first == ThemeBibliothek.hell)
        #expect(ThemeBibliothek.hell.kennung == ThemeBibliothek.standardKennung)
        var geaendert = ThemeBibliothek.hell
        geaendert.werte["color-text"] = "#000000"
        #expect(throws: ThemeBibliothekFehler.standardUnveraenderlich) { try b.speichere(geaendert) }
        #expect(throws: ThemeBibliothekFehler.standardUnveraenderlich) { try b.loesche(ThemeBibliothek.standardKennung) }
    }

    @Test func neuesThemeHatEigeneKennungUndVersion1() {
        var b = ThemeBibliothek()
        let t = b.neu(name: "Firma")
        #expect(t.version == 1)
        #expect(t.kennung != ThemeBibliothek.standardKennung)
        #expect(b.alle.map(\.name) == ["Hell"] + ThemeBibliothek.mitgeliefert.map(\.name) + ["Firma"])
    }

    @Test func speichernErhoehtVersion() throws {
        var b = ThemeBibliothek()
        var t = b.neu(name: "Firma")
        t.werte["color-accent"] = "#004488"
        try b.speichere(t)
        #expect(b.theme(t.kennung)?.version == 2)
        #expect(b.theme(t.kennung)?.werte["color-accent"] == "#004488")
    }

    @Test func duplizierenErzeugtUnabhaengigeKopie() throws {
        var b = ThemeBibliothek()
        var t = b.neu(name: "Firma")
        t.werte["color-accent"] = "#004488"
        try b.speichere(t)
        let kopie = try b.dupliziere(t.kennung, name: "Firma grün")
        #expect(kopie.kennung != t.kennung)
        #expect(kopie.version == 1)
        #expect(kopie.werte == b.theme(t.kennung)?.werte)
        #expect(try b.dupliziere(ThemeBibliothek.standardKennung, name: "Mein Hell").werte == ThemeBibliothek.hell.werte)
    }

    @Test func umbenennenUndLoeschen() throws {
        var b = ThemeBibliothek()
        let t = b.neu(name: "Firma")
        try b.benenne(t.kennung, in: "Firma 2026")
        #expect(b.theme(t.kennung)?.name == "Firma 2026")
        try b.loesche(t.kennung)
        #expect(b.theme(t.kennung) == nil)
    }

    @Test func statusEinerThemeKopie() throws {
        var b = ThemeBibliothek()
        let t = b.neu(name: "Firma")
        let kopie = b.theme(t.kennung)!
        #expect(b.status(von: kopie) == .aktuell)

        var neuer = kopie
        neuer.werte["font-body"] = "Inter, sans-serif"
        try b.speichere(neuer)
        #expect(b.status(von: kopie) == .updateVerfuegbar(b.theme(t.kennung)!))

        try b.loesche(t.kennung)
        #expect(b.status(von: kopie) == .nichtInBibliothek)
        #expect(b.status(von: ThemeBibliothek.hell) == .aktuell)
    }

    @Test func fremdesThemeUebernehmen() {
        var b = ThemeBibliothek()
        let fremd = Theme(name: "Kollegin", werte: ["color-accent": "#aa0055"], kennung: "fremd-1", version: 7)
        #expect(b.status(von: fremd) == .nichtInBibliothek)
        b.uebernimm(fremd)
        #expect(b.theme("fremd-1") == fremd)
        #expect(b.status(von: fremd) == .aktuell)
    }

    @Test func bibliothekLaesstSichSpeichernUndLaden() throws {
        var b = ThemeBibliothek()
        _ = b.neu(name: "Firma")
        let daten = try JSONEncoder().encode(b)
        #expect(try JSONDecoder().decode(ThemeBibliothek.self, from: daten) == b)
    }
}

@Suite("Theme-Herkunft im Deck")
struct ThemeHerkunftTests {
    @Test func herkunftBleibtBeimSpeichernErhalten() throws {
        let theme = Theme(name: "Firma", werte: [:], kennung: "abc", version: 3)
        let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")], theme: theme)
        let gelesen = try Deck(package: deck.package())
        #expect(gelesen.theme.kennung == "abc")
        #expect(gelesen.theme.version == 3)
    }

    @Test func altesThemeOhneKennungBekommtEine() throws {
        let json = ##"{"name":"Alt","schemaVersion":1,"werte":{"color-accent":"#004488"}}"##
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(!theme.kennung.isEmpty)
        #expect(theme.kennung != ThemeBibliothek.standardKennung)
        #expect(theme.version == 1)
    }

    @Test func altesStandardThemeBleibtStandard() throws {
        let json = #"{"name":"Standard","schemaVersion":1,"werte":{}}"#
        #expect(try JSONDecoder().decode(Theme.self, from: Data(json.utf8)).kennung == ThemeBibliothek.standardKennung)
    }
}
