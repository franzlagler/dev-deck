import Foundation
import Testing
@testable import DevDeckCore

@Suite("Textalternative eines Mediums")
struct MediumTextalternativeTests {
    private func deck() -> Deck {
        var d = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        d.fuegeMediumHinzu(dateiname: "logo.png", daten: Data([1]))
        return d
    }

    @Test func neuesMediumHatKeineTextalternative() {
        #expect(deck().textalternative(vonMedium: "logo.png") == Textalternative())
    }

    @Test func bildHTMLEnthaeltDieTextalternative() {
        var d = deck()
        d.setzeTextalternative(Textalternative(text: "Logo der Firma \"Beispiel\" & Co"), fuerMedium: "logo.png")
        let html = d.bildHTML(fuerMedium: "logo.png")
        #expect(html == #"<img src="medien/logo.png" alt="Logo der Firma &quot;Beispiel&quot; &amp; Co">"#)
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>S</h2>" + html)).isEmpty)
    }

    @Test func dekorativesMedium() {
        var d = deck()
        d.setzeTextalternative(Textalternative(text: "egal", dekorativ: true), fuerMedium: "logo.png")
        let html = d.bildHTML(fuerMedium: "logo.png")
        #expect(html == #"<img src="medien/logo.png" alt="">"#)
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>S</h2>" + html)).isEmpty)
    }

    @Test func ohneTextalternativeMeldetRegel3() {
        let html = deck().bildHTML(fuerMedium: "logo.png")
        // Without a text alternative alt is omitted – the rule „Textalternativen“ requires it (alt="" would mean „dekorativ“).
        #expect(html == #"<img src="medien/logo.png">"#)
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>S</h2>" + html)).map(\.regel) == [.textalternative])
    }

    @Test func verweisMitSonderzeichenImNamen() {
        #expect(Deck(sprache: "de", slides: []).bildHTML(fuerMedium: "a&b.png").hasPrefix(#"<img src="medien/a&amp;b.png""#))
    }

    @Test func wirdImPackageGespeichert() throws {
        var d = deck()
        d.setzeTextalternative(Textalternative(text: "Logo"), fuerMedium: "logo.png")
        let geladen = try Deck(package: d.package())
        #expect(geladen.textalternative(vonMedium: "logo.png") == Textalternative(text: "Logo"))
        #expect(geladen == d)
    }

    @Test func leereTextalternativeWirdNichtGespeichert() {
        var d = deck()
        d.setzeTextalternative(Textalternative(text: "Logo"), fuerMedium: "logo.png")
        d.setzeTextalternative(Textalternative(), fuerMedium: "logo.png")
        #expect(d.textalternativen.isEmpty)
    }

    @Test func altesPackageOhneTextalternativen() throws {
        let manifest = #"{"sprache":"de","slides":["a"]}"#
        let package = FileWrapper(directoryWithFileWrappers: [
            "manifest.json": FileWrapper(regularFileWithContents: Data(manifest.utf8)),
            "slides": FileWrapper(directoryWithFileWrappers: ["a.html": FileWrapper(regularFileWithContents: Data("<h2>A</h2>".utf8))]),
        ])
        #expect(try Deck(package: package).textalternativen.isEmpty)
    }

    @Test func loeschenEntferntAuchDieTextalternative() {
        var d = deck()
        d.setzeTextalternative(Textalternative(text: "Logo"), fuerMedium: "logo.png")
        d.loescheMedium("logo.png")
        #expect(d.textalternativen.isEmpty)
    }
}

@Suite("Medium umbenennen")
struct MediumUmbenennenTests {
    private func deck() -> Deck {
        var d = Deck(sprache: "de", slides: [Slide(id: "a", html: #"<h2>A</h2><img src="medien/logo.png" alt="Logo">"#)])
        d.fuegeMediumHinzu(dateiname: "logo.png", daten: Data([1]))
        d.fuegeMediumHinzu(dateiname: "foto.jpg", daten: Data([2]))
        d.setzeTextalternative(Textalternative(text: "Logo"), fuerMedium: "logo.png")
        return d
    }

    @Test func nameWirdVereinheitlichtUndEndungBleibt() throws {
        var d = deck()
        let neu = try d.benenneMediumUm("logo.png", in: "Firmen Logo")
        #expect(neu == "firmen-logo.png")
        #expect(d.medien["firmen-logo.png"] == Data([1]))
        #expect(d.medien["logo.png"] == nil)
        #expect(d.textalternative(vonMedium: "firmen-logo.png") == Textalternative(text: "Logo"))
    }

    @Test func angegebeneEndungWirdIgnoriert() throws {
        var d = deck()
        #expect(try d.benenneMediumUm("logo.png", in: "marke.svg") == "marke.png")
    }

    @Test func verweiseInFolienBleibenUnveraendert() throws {
        var d = deck()
        try d.benenneMediumUm("logo.png", in: "marke")
        #expect(d.slides[0].html.contains("medien/logo.png"))
        #expect(Verweispruefung.pruefe(d).map(\.verweis) == ["medien/logo.png"])
    }

    @Test func vergebenerNameIstFehler() {
        var d = deck()
        d.fuegeMediumHinzu(dateiname: "marke.jpg", daten: Data([3]))
        #expect(throws: MedienFehler.nameVergeben("marke.jpg")) { try d.benenneMediumUm("foto.jpg", in: "Marke") }
    }

    @Test func gleicherNameAendertNichts() throws {
        var d = deck()
        let vorher = d
        #expect(try d.benenneMediumUm("foto.jpg", in: "foto") == "foto.jpg")
        #expect(d == vorher)
    }

    @Test func leererNameIstFehler() {
        var d = deck()
        #expect(throws: MedienFehler.nameLeer) { try d.benenneMediumUm("logo.png", in: " ?! ") }
    }
}

@Suite("Agent sieht Textalternativen")
struct AgentMedienTests {
    @Test func medienAuflistenNenntTextalternative() {
        var d = Deck(sprache: "de", slides: [])
        d.fuegeMediumHinzu(dateiname: "logo.png", daten: Data([1]))
        d.setzeTextalternative(Textalternative(text: "Logo der Firma"), fuerMedium: "logo.png")
        var w = AgentWerkzeuge()
        let ergebnis = w.fuehreAus(name: "medien_auflisten", eingabe: [:], deck: &d)
        let medium = ergebnis.inhalt["medien"]?.liste?.first
        #expect(medium?["textalternative"]?.text == "Logo der Firma")
        #expect(medium?["dekorativ"]?.bool == false)
        #expect(medium?["img"]?.text == #"<img src="medien/logo.png" alt="Logo der Firma">"#)
    }
}
