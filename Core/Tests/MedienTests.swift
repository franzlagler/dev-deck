import Foundation
import Testing
@testable import DevDeckCore

@Suite("Medien")
struct MedienTests {
    private let png = Data([0x89, 0x50, 0x4E, 0x47])

    @Test func mediumHinzufuegenLiefertVerweis() {
        var deck = Deck(sprache: "de", slides: [])
        let name = deck.fuegeMediumHinzu(dateiname: "Architektur.png", daten: png)
        #expect(name == "architektur.png")
        #expect(deck.medien[name] == png)
        #expect(Deck.verweis(aufMedium: name) == "medien/architektur.png")
    }

    @Test func dateinamenWerdenVereinheitlicht() {
        var deck = Deck(sprache: "de", slides: [])
        #expect(deck.fuegeMediumHinzu(dateiname: "Mein Bild (final).PNG", daten: png) == "mein-bild-final.png")
        #expect(deck.fuegeMediumHinzu(dateiname: "Übersicht.svg", daten: png) == "uebersicht.svg")
    }

    @Test func gleicherNameBekommtZaehler() {
        var deck = Deck(sprache: "de", slides: [])
        let a = deck.fuegeMediumHinzu(dateiname: "logo.png", daten: png)
        let b = deck.fuegeMediumHinzu(dateiname: "logo.png", daten: Data([1]))
        #expect(a == "logo.png")
        #expect(b == "logo-2.png")
        #expect(deck.medien.count == 2)
    }

    @Test func mediumLoeschen() {
        var deck = Deck(sprache: "de", slides: [])
        let name = deck.fuegeMediumHinzu(dateiname: "a.png", daten: png)
        deck.loescheMedium(name)
        #expect(deck.medien.isEmpty)
    }

    @Test func medienWerdenImPackageGespeichert() throws {
        var deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        deck.fuegeMediumHinzu(dateiname: "a.png", daten: png)
        let package = try deck.package()
        #expect(package.fileWrappers?["medien"]?.fileWrappers?["a.png"]?.regularFileContents == png)
        #expect(try Deck(package: package) == deck)
    }

    @Test func packageOhneMedienordnerIstGueltig() throws {
        let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        #expect(try Deck(package: deck.package()).medien.isEmpty)
    }

    @Test func verwendungenEinesMediums() {
        var deck = Deck(sprache: "de", slides: [
            Slide(id: "a", html: #"<img src="medien/logo.png" alt="Logo">"#),
            Slide(id: "b", html: "<p>ohne Bild</p>"),
            Slide(id: "c", html: #"<img src="medien/logo.png" alt="Logo"><img src="medien/logo.png" alt="">"#),
        ])
        let name = deck.fuegeMediumHinzu(dateiname: "logo.png", daten: png)
        #expect(deck.verwendungen(vonMedium: name) == ["a", "c"])
        #expect(deck.verwendungen(vonMedium: "unbenutzt.png").isEmpty)
    }

    @Test func nurBildformateSindErlaubt() {
        #expect(Deck.istUnterstuetztesMedium("foto.JPG"))
        #expect(Deck.istUnterstuetztesMedium("grafik.svg"))
        #expect(!Deck.istUnterstuetztesMedium("skript.js"))
        #expect(!Deck.istUnterstuetztesMedium("ohne-endung"))
    }
}

@Suite("Verweisfehler")
struct VerweisfehlerTests {
    private func deck(_ html: String, medien: [String] = []) -> Deck {
        var d = Deck(sprache: "de", slides: [Slide(id: "s", html: html)])
        for name in medien { d.fuegeMediumHinzu(dateiname: name, daten: Data([0])) }
        return d
    }

    @Test func vorhandenesMediumIstOk() {
        #expect(Verweispruefung.pruefe(deck(#"<img src="medien/a.png" alt="A">"#, medien: ["a.png"])).isEmpty)
    }

    @Test func fehlendesMediumIstVerweisfehler() {
        let fehler = Verweispruefung.pruefe(deck(#"<img src="medien/fehlt.png" alt="A">"#))
        #expect(fehler == [Verweisfehler(slideID: "s", verweis: "medien/fehlt.png")])
    }

    @Test func relativerVerweisAusserhalbDerMedienIstVerweisfehler() {
        #expect(Verweispruefung.pruefe(deck(#"<img src="architektur.png" alt="A">"#)).count == 1)
        #expect(Verweispruefung.pruefe(deck(#"<img src="../geheim.png" alt="A">"#)).count == 1)
    }

    @Test func externeUndEingebetteteQuellenWerdenNichtGeprueft() {
        #expect(Verweispruefung.pruefe(deck(#"<img src="https://example.com/a.png" alt="A">"#)).isEmpty)
        #expect(Verweispruefung.pruefe(deck(#"<img src="data:image/png;base64,AAAA" alt="A">"#)).isEmpty)
    }

    @Test func prozentkodierteVerweiseWerdenAufgeloest() {
        var d = Deck(sprache: "de", slides: [])
        d.medien["a b.png"] = Data([0]) // e.g. placed into the package from outside
        d.slides = [Slide(id: "s", html: #"<img src="medien/a%20b.png" alt="A">"#)]
        #expect(Verweispruefung.pruefe(d).isEmpty)
    }

    @Test func verweisfehlerSindKeineBefunde() {
        let d = deck(#"<h2>Titel</h2><img src="medien/fehlt.png" alt="A">"#)
        #expect(Verweispruefung.pruefe(d).count == 1)
        #expect(Regelwerk.standard.pruefe(d).isEmpty)
    }
}
