import Foundation
import Testing
@testable import DevDeckCore

/// Standbild und Untertitel gehören zu ihrem Video und erscheinen nur in dessen Details (ADR 0014).
@Suite("Zubehör eines Videos")
struct VideoZubehoerTests {
    private func deck() -> Deck {
        var d = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        d.fuegeMediumHinzu(dateiname: "demo.mp4", daten: Data([1]))
        d.fuegeMediumHinzu(dateiname: "logo.png", daten: Data([2]))
        return d
    }

    @Test func standbildGehoertZumVideo() {
        var d = deck()
        let name = d.fuegeStandbildHinzu(Data([3]), zuVideo: "demo.mp4")
        #expect(name == "demo-standbild.jpg")
        #expect(d.medien[name] == Data([3]))
        #expect(d.zubehoer(vonVideo: "demo.mp4").standbild == name)
        #expect(d.istZubehoer(name))
        #expect(d.hauptmedien == ["demo.mp4", "logo.png"])
    }

    @Test func eigenesStandbildErsetztUndBehaeltDenNamen() {
        var d = deck()
        d.slides[0].html = "<h2>A</h2>" + d.videoHTML(.init(medium: "demo.mp4", mitTon: false, untertitel: nil, audiodeskription: nil,
                                                          beschreibung: "B", standbild: d.fuegeStandbildHinzu(Data([3]), zuVideo: "demo.mp4")))
        // Ein selbst gewähltes Bild ersetzt das erste Bild – unter demselben Namen, damit Folien keinen Verweisfehler bekommen.
        let neu = d.fuegeStandbildHinzu(Data([9]), zuVideo: "demo.mp4")
        #expect(neu == "demo-standbild.jpg")
        #expect(d.medien[neu] == Data([9]))
        #expect(d.medien.keys.filter { $0.contains("standbild") }.count == 1)
        #expect(Verweispruefung.pruefe(d).isEmpty)
    }

    @Test func untertitelGehoerenZumVideo() {
        var d = deck()
        let de = d.fuegeUntertitelHinzu(dateiname: "Demo DE.vtt", daten: Data("WEBVTT".utf8), zuVideo: "demo.mp4")
        let en = d.fuegeUntertitelHinzu(dateiname: "demo-en.vtt", daten: Data("WEBVTT".utf8), zuVideo: "demo.mp4")
        #expect(d.zubehoer(vonVideo: "demo.mp4").untertitel == [de, en])
        #expect(d.hauptmedien == ["demo.mp4", "logo.png"])
        d.entferneUntertitel(de, vonVideo: "demo.mp4")
        #expect(d.zubehoer(vonVideo: "demo.mp4").untertitel == [en])
        #expect(d.medien[de] == nil)
    }

    @Test func loserUntertitelFindetSeinVideoAmNamen() {
        var d = deck()
        #expect(d.videoFuerUntertitel("demo.vtt") == "demo.mp4")
        #expect(d.videoFuerUntertitel("demo.de.vtt") == "demo.mp4")
        #expect(d.videoFuerUntertitel("anderes.vtt") == nil)
    }

    @Test func loeschenNimmtDasZubehoerMit() {
        var d = deck()
        let standbild = d.fuegeStandbildHinzu(Data([3]), zuVideo: "demo.mp4")
        let untertitel = d.fuegeUntertitelHinzu(dateiname: "demo.vtt", daten: Data([4]), zuVideo: "demo.mp4")
        d.loescheMedium("demo.mp4")
        #expect(d.medien[standbild] == nil && d.medien[untertitel] == nil)
        #expect(d.zubehoer.isEmpty)
    }

    @Test func umbenennenBehaeltDieZuordnung() throws {
        var d = deck()
        let standbild = d.fuegeStandbildHinzu(Data([3]), zuVideo: "demo.mp4")
        let neu = try d.benenneMediumUm("demo.mp4", in: "Einführung")
        #expect(neu == "einfuehrung.mp4")
        #expect(d.zubehoer(vonVideo: "einfuehrung.mp4").standbild == standbild)
        #expect(d.zubehoer["demo.mp4"] == nil)
    }

    @Test func wirdImPackageGespeichert() throws {
        var d = deck()
        d.fuegeStandbildHinzu(Data([3]), zuVideo: "demo.mp4")
        d.fuegeUntertitelHinzu(dateiname: "demo.vtt", daten: Data([4]), zuVideo: "demo.mp4")
        let geladen = try Deck(package: d.package())
        #expect(geladen == d)
        #expect(geladen.zubehoer(vonVideo: "demo.mp4").untertitel == ["demo.vtt"])
    }

    @Test func videoHTMLNimmtDasStandbildDesVideos() {
        var d = deck()
        d.fuegeStandbildHinzu(Data([3]), zuVideo: "demo.mp4")
        let html = d.videoHTML(.init(medium: "demo.mp4", mitTon: false, untertitel: nil, audiodeskription: nil,
                                     beschreibung: "B", standbild: d.zubehoer(vonVideo: "demo.mp4").standbild))
        #expect(html.contains(#"poster="medien/demo-standbild.jpg""#))
    }
}

@Suite("Agent sieht Videos mit Zubehör")
struct AgentVideoTests {
    @Test func medienAuflistenNenntZubehoerBeimVideo() {
        var d = Deck(sprache: "de", slides: [])
        d.fuegeMediumHinzu(dateiname: "demo.mp4", daten: Data([1]))
        d.fuegeMediumHinzu(dateiname: "logo.png", daten: Data([2]))
        d.fuegeStandbildHinzu(Data([3]), zuVideo: "demo.mp4")
        d.fuegeUntertitelHinzu(dateiname: "demo.vtt", daten: Data([4]), zuVideo: "demo.mp4")
        var w = AgentWerkzeuge()
        let liste = w.fuehreAus(name: "medien_auflisten", eingabe: [:], deck: &d).inhalt["medien"]?.liste ?? []
        #expect(liste.map { $0["name"]?.text } == ["demo.mp4", "logo.png"])
        let video = liste[0]
        #expect(video["art"]?.text == "video")
        #expect(video["standbild"]?.text == "medien/demo-standbild.jpg")
        #expect(video["untertitel"]?.liste == ["medien/demo.vtt"])
        #expect(video["img"] == nil)
        #expect(liste[1]["art"]?.text == "bild")
        #expect(liste[1]["img"]?.text == #"<img src="medien/logo.png">"#)
    }
}
