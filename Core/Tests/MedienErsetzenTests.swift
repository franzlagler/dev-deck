import Foundation
import Testing
@testable import DevDeckCore

@Suite("Kennwert eines Mediums")
struct MedienKennwertTests {
    @Test func gleicherInhaltGleicherKennwert() {
        #expect(Data([1, 2, 3]).kennwert == Data([1, 2, 3]).kennwert)
    }

    @Test func gleicheGroesseAndererInhaltAndererKennwert() {
        #expect(Data([1, 2, 3]).kennwert != Data([1, 2, 4]).kennwert)
        let gross = Data(repeating: 7, count: 100_000)
        var geaendert = gross
        geaendert[10] = 8
        var amEnde = gross
        amEnde[99_990] = 8
        #expect(gross.kennwert != geaendert.kennwert)
        #expect(gross.kennwert != amEnde.kennwert)
    }
}

@Suite("Medium ersetzen")
struct MedienErsetzenTests {
    private func deck() -> Deck {
        var deck = Deck(sprache: "de", slides: [Slide(id: "s", html: #"<h2>T</h2><img src="medien/logo.png" alt="Logo">"#)])
        deck.fuegeMediumHinzu(dateiname: "logo.png", daten: Data([1, 2, 3]))
        deck.setzeTextalternative(Textalternative(text: "Das Logo"), fuerMedium: "logo.png")
        return deck
    }

    @Test func inhaltWirdAusgetauschtNameUndTextalternativeBleiben() throws {
        var deck = deck()
        try deck.ersetzeMedium("logo.png", durch: Data([9, 9]), dateiname: "neues-logo.png")
        #expect(deck.medien["logo.png"] == Data([9, 9]))
        #expect(deck.medien.count == 1)
        #expect(deck.textalternative(vonMedium: "logo.png").text == "Das Logo")
        #expect(Verweispruefung.pruefe(deck).isEmpty)
    }

    @Test func gleicheGroesseWirdTrotzdemErsetzt() throws {
        var deck = deck()
        try deck.ersetzeMedium("logo.png", durch: Data([7, 7, 7]), dateiname: "logo.png")
        #expect(deck.medien["logo.png"] == Data([7, 7, 7]))
    }

    @Test func unbekanntesMediumWirdAbgelehnt() {
        var deck = deck()
        #expect(throws: MedienFehler.mediumFehlt("nope.png")) {
            try deck.ersetzeMedium("nope.png", durch: Data([1]), dateiname: "nope.png")
        }
    }

    @Test func andereMedienartWirdAbgelehnt() {
        var deck = deck()
        #expect(throws: MedienFehler.andereArt) {
            try deck.ersetzeMedium("logo.png", durch: Data([1]), dateiname: "film.mp4")
        }
        #expect(deck.medien["logo.png"] == Data([1, 2, 3]))
    }

    @Test func dateinameMitUnbekannterEndungWirdAbgelehnt() {
        var deck = deck()
        #expect(throws: MedienFehler.andereArt) {
            try deck.ersetzeMedium("logo.png", durch: Data([1]), dateiname: "notiz.txt")
        }
    }

    @Test func andereBildendungWirdAbgelehnt() {
        // Der Name bleibt, also muss auch das Format bleiben: Ein SVG unter „logo.png“ würde nicht mehr angezeigt.
        var deck = deck()
        #expect(throws: MedienFehler.andereArt) {
            try deck.ersetzeMedium("logo.png", durch: Data([5]), dateiname: "foto.svg")
        }
    }

    @Test func jpgUndJpegGeltenAlsGleich() throws {
        var deck = Deck(sprache: "de", slides: [])
        deck.fuegeMediumHinzu(dateiname: "foto.jpg", daten: Data([1]))
        try deck.ersetzeMedium("foto.jpg", durch: Data([2]), dateiname: "Anderes Foto.JPEG")
        #expect(deck.medien["foto.jpg"] == Data([2]))
    }

    @Test func endungGrossUndKleinEgal() throws {
        var deck = deck()
        try deck.ersetzeMedium("logo.png", durch: Data([5]), dateiname: "NEU.PNG")
        #expect(deck.medien["logo.png"] == Data([5]))
    }
}
