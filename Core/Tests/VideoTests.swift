import Foundation
import Testing
@testable import DevDeckCore

@Suite("Regel „Videos“: Video")
struct VideoRegelTests {
    private func befunde(_ html: String) -> [Befund] {
        Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2>" + html)).filter { $0.regel == .video }
    }

    private let untertitel = #"<track kind="captions" src="medien/demo.vtt" srclang="de" label="Deutsch">"#


    @Test func mitTonUntertitelUndAudiodeskription() {
        #expect(befunde(#"<video src="medien/demo.mp4" controls data-audio-description="not-needed">\#(untertitel)</video>"#).isEmpty)
        #expect(befunde(#"<video src="medien/demo.mp4" controls data-audio-description="included">\#(untertitel)</video>"#).isEmpty)
    }

    @Test func mitTonOhneUntertitel() {
        let gefunden = befunde(#"<video src="medien/demo.mp4" controls data-audio-description="not-needed"></video>"#)
        #expect(gefunden.count == 1)
        #expect(gefunden.first?.meldung.contains("Untertitel") == true)
        // Untertitel einer anderen Art (z. B. subtitles) reichen nicht.
        #expect(befunde(#"<video src="medien/demo.mp4" controls data-audio-description="not-needed"><track kind="subtitles" src="medien/demo.vtt"></video>"#).count == 1)
    }

    @Test func mitTonOhneAngabeZurAudiodeskription() {
        let gefunden = befunde(#"<video src="medien/demo.mp4" controls>\#(untertitel)</video>"#)
        #expect(gefunden.count == 1)
        #expect(gefunden.first?.meldung.contains("data-audio-description") == true)
        #expect(befunde(#"<video src="medien/demo.mp4" controls data-audio-description="vielleicht">\#(untertitel)</video>"#).count == 1)
    }

    @Test func ohneTonMitBeschreibung() {
        #expect(befunde(#"<figure><video src="medien/demo.mp4" controls muted></video><figcaption>Ein Klick auf Teilen öffnet den Dialog.</figcaption></figure>"#).isEmpty)
        #expect(befunde(#"<video src="medien/demo.mp4" controls muted aria-describedby="b"></video><p id="b">Beschreibung</p>"#).isEmpty)
    }

    @Test func ohneTonOhneBeschreibung() {
        let gefunden = befunde(#"<video src="medien/demo.mp4" controls muted></video>"#)
        #expect(gefunden.count == 1)
        #expect(gefunden.first?.meldung.contains("Beschreibung") == true)
        #expect(befunde(#"<figure><video src="medien/demo.mp4" controls muted></video><figcaption> </figcaption></figure>"#).count == 1)
    }

    @Test func immerBedienelemente() {
        let gefunden = befunde(#"<figure><video src="medien/demo.mp4" muted></video><figcaption>B</figcaption></figure>"#)
        #expect(gefunden.count == 1)
        #expect(gefunden.first?.meldung.contains("controls") == true)
    }

    @Test func autoplayNurOhneTon() {
        #expect(befunde(#"<figure><video src="medien/demo.mp4" controls muted autoplay loop></video><figcaption>B</figcaption></figure>"#).isEmpty)
        let mitTon = befunde(#"<video src="medien/demo.mp4" controls autoplay data-audio-description="not-needed">\#(untertitel)</video>"#)
        #expect(mitTon.count == 1)
        #expect(mitTon.first?.meldung.contains("autoplay") == true)
    }
}

@Suite("Video als Element")
struct VideoElementTests {
    private func deck(_ sprache: String = "de") -> Deck {
        var d = Deck(sprache: sprache, slides: [Slide(id: "a", html: "<h2>A</h2>")])
        d.fuegeMediumHinzu(dateiname: "demo.mp4", daten: Data([1]))
        d.fuegeMediumHinzu(dateiname: "demo.vtt", daten: Data("WEBVTT".utf8))
        d.fuegeMediumHinzu(dateiname: "demo-standbild.jpg", daten: Data([2]))
        return d
    }

    @Test func videosUndUntertitelSindMedien() {
        #expect(Deck.istUnterstuetztesMedium("demo.mp4"))
        #expect(Deck.istUnterstuetztesMedium("demo.MOV"))
        #expect(Deck.istUnterstuetztesMedium("demo.m4v"))
        #expect(Deck.istUnterstuetztesMedium("demo.vtt"))
        #expect(Deck.art(vonMedium: "demo.mp4") == .video)
        #expect(Deck.art(vonMedium: "demo.vtt") == .untertitel)
        #expect(Deck.art(vonMedium: "logo.png") == .bild)
    }

    @Test func mitTonUndUntertiteln() {
        let d = deck()
        let html = d.videoHTML(.init(medium: "demo.mp4", mitTon: true, untertitel: "demo.vtt", audiodeskription: .nichtNoetig,
                                     beschreibung: "", standbild: "demo-standbild.jpg"))
        #expect(html == """
        <figure>
          <video src="medien/demo.mp4" controls poster="medien/demo-standbild.jpg" data-audio-description="not-needed">
            <track kind="captions" src="medien/demo.vtt" srclang="de" label="Deutsch">
          </video>
        </figure>
        """)
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2>" + html)).isEmpty)
        #expect(Verweispruefung.pruefe(Deck(sprache: "de", slides: [Slide(id: "s", html: "<h2>T</h2>" + html)], medien: d.medien)).isEmpty)
    }

    @Test func ohneTonMitBeschreibung() {
        let html = deck("en").videoHTML(.init(medium: "demo.mp4", mitTon: false, untertitel: nil, audiodeskription: nil,
                                             beschreibung: "Clicking “Share” <opens> the dialog.", standbild: nil))
        #expect(html == """
        <figure>
          <video src="medien/demo.mp4" controls muted></video>
          <figcaption>Clicking “Share” &lt;opens&gt; the dialog.</figcaption>
        </figure>
        """)
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2>" + html)).isEmpty)
    }

    @Test func untertitelBeschriftungInDerSpracheDesDecks() {
        let html = deck("en").videoHTML(.init(medium: "demo.mp4", mitTon: true, untertitel: "demo.vtt", audiodeskription: .imTon,
                                             beschreibung: "", standbild: nil))
        #expect(html.contains(#"<track kind="captions" src="medien/demo.vtt" srclang="en" label="English">"#))
        #expect(html.contains(#"data-audio-description="included""#))
    }

    @Test func verweiseAufVideoUntertitelUndStandbild() {
        let html = #"<video src="medien/fehlt.mp4" poster="medien/fehlt.jpg" controls><track kind="captions" src="medien/fehlt.vtt"></video>"#
        let fehler = Verweispruefung.pruefe(Deck(sprache: "de", slides: [Slide(id: "s", html: html)]))
        #expect(Set(fehler.map(\.verweis)) == ["medien/fehlt.mp4", "medien/fehlt.jpg", "medien/fehlt.vtt"])
        var d = deck()
        d.slides[0].html = "<h2>A</h2>" + d.videoHTML(.init(medium: "demo.mp4", mitTon: true, untertitel: "demo.vtt",
                                                          audiodeskription: .nichtNoetig, beschreibung: "", standbild: "demo-standbild.jpg"))
        #expect(d.verwendungen(vonMedium: "demo.vtt") == ["a"])
        #expect(d.verwendungen(vonMedium: "demo-standbild.jpg") == ["a"])
    }

    @Test func textfassungNimmtDieBildunterschrift() {
        let slide = Slide(id: "a", html: #"<h2>A</h2><figure><video src="medien/demo.mp4" controls muted></video><figcaption>Der Dialog öffnet sich.</figcaption></figure>"#)
        let html = Textfassung.html(fuer: Deck(sprache: "de", slides: [slide]), mitNotizen: false)
        #expect(html.contains("Der Dialog öffnet sich."))
        #expect(!html.contains("<video") && !html.contains("demo.mp4"))
    }

    @Test func geruestPasstVideosEin() {
        #expect(FolienGeruest.folienStil.contains("img, svg, video { max-width: 100%; }"))
    }

    @Test func elementInDerGalerie() {
        #expect(FolienElement.video.gruppe == "Medien")
        #expect(FolienElement.video.brauchtDialog)
        #expect(FolienElement.video.name == "Video")
    }

    @Test func agentKenntDieRegel() {
        #expect(AgentKontext.systemPrompt.contains("data-audio-description"))
        #expect(AgentKontext.systemPrompt.contains(#"kind="captions""#))
    }
}

@Suite("Video im HTML-Export")
struct VideoExportTests {
    private var skript: String {
        String(decoding: HTMLExport.dateien(fuer: Deck(sprache: "de", slides: []))["steuerung.js"]!, as: UTF8.self)
    }

    @Test func leertasteInDenVideosteuerungenBlaettertNicht() {
        #expect(skript.contains(#"if (ereignis.target.closest?.("video")) return;"#))
    }

    @Test func tasteVStartetUndStopptDasVideo() {
        #expect(skript.contains(#"else if (taste === "v" || taste === "V") video();"#))
    }

    @Test func folienwechselHaeltVideosAn() {
        // Ein Video auf einer verlassenen Folie darf nicht unsichtbar weiterlaufen.
        #expect(skript.contains(#"for (const v of document.querySelectorAll("video")) v.pause();"#))
    }

    @Test func videoUndUntertitelWerdenMitgenommen() {
        var d = Deck(sprache: "de", slides: [])
        d.fuegeMediumHinzu(dateiname: "demo.mp4", daten: Data([1]))
        d.fuegeMediumHinzu(dateiname: "demo.vtt", daten: Data([2]))
        let dateien = HTMLExport.dateien(fuer: d)
        #expect(dateien["medien/demo.mp4"] != nil && dateien["medien/demo.vtt"] != nil)
    }
}
