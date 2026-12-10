import Foundation
import Testing
@testable import DevDeckCore

/// Background images in the Theme, per area; the slide takes precedence (ADR 0028).
@Suite("Bilder im Theme")
struct ThemeBilderTests {
    private let jpeg = Data([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10])

    private func themeMitBild() -> Theme {
        var t = Theme(name: "T", gestaltung: ["title-background": "image"])
        t.bilder["title-background"] = jpeg
        return t
    }

    private func titelfolie(_ hintergrund: Hintergrund? = nil) -> Slide {
        Slide(id: "t", html: "<hgroup><h2>Titel</h2><p>Untertitel</p></hgroup>", hintergrund: hintergrund, folienart: .titelfolie)
    }

    @Test func bilderStehenNichtImJSON() throws {
        let daten = try JSONEncoder().encode(themeMitBild())
        #expect(!String(decoding: daten, as: UTF8.self).contains("bilder"))
        #expect(try JSONDecoder().decode(Theme.self, from: daten).bilder.isEmpty)
    }

    @Test func imDeckPaketNebenDemTheme() throws {
        let deck = Deck(sprache: "de", slides: [titelfolie()], theme: themeMitBild())
        let paket = try deck.package()
        #expect(paket.fileWrappers?["theme-bilder"]?.fileWrappers?["title-background.jpg"]?.regularFileContents == jpeg)
        #expect(try Deck(package: paket).theme.bilder == ["title-background": jpeg])
        // Without images no folder.
        #expect(try Deck(sprache: "de", slides: []).package().fileWrappers?["theme-bilder"] == nil)
    }

    @Test func folieOhneEigenenHintergrundZeigtDasThemeBild() {
        let deck = Deck(sprache: "de", slides: [titelfolie()], theme: themeMitBild())
        let bild = #"<img class="background" src="theme-bilder/title-background.jpg" alt="">"#
        // In editing, presentation and export – not only with a placeholder.
        #expect(FolienGeruest.dokument(fuer: deck.slides[0], in: deck).contains(bild))
        #expect(FolienGeruest.dokument(fuer: deck.slides[0], in: deck, platzhalter: true).contains(bild))
        #expect(!FolienGeruest.dokument(fuer: deck.slides[0], in: deck, platzhalter: true).contains("placeholder"))
        #expect(deck.theme.themeBild(fuer: deck.slides[0]) == "title-background")
    }

    @Test func eigenerHintergrundDerFolieHatVorrang() {
        var deck = Deck(sprache: "de", slides: [titelfolie(.bild("eigenes.jpg"))], theme: themeMitBild())
        deck.medien["eigenes.jpg"] = jpeg
        let html = FolienGeruest.dokument(fuer: deck.slides[0], in: deck)
        #expect(html.contains(#"src="medien/eigenes.jpg""#))
        #expect(!html.contains("theme-bilder/"))
        let mitFarbe = Slide(id: "f", html: "<h2>T</h2>", hintergrund: .farbe("#123456"), folienart: .titelfolie)
        #expect(!FolienGeruest.dokument(fuer: mitFarbe, in: Deck(sprache: "de", slides: [mitFarbe], theme: themeMitBild())).contains("theme-bilder/"))
    }

    @Test func ohneBildWieBisher() {
        let t = Theme(name: "T", gestaltung: ["title-background": "image"])
        let deck = Deck(sprache: "de", slides: [titelfolie()], theme: t)
        #expect(FolienGeruest.dokument(fuer: deck.slides[0], in: deck, platzhalter: true).contains("background placeholder"))
        #expect(!FolienGeruest.dokument(fuer: deck.slides[0], in: deck).contains("img class=\"background"))
        // An image without the choice „Bild“ shows nothing.
        var ohneWahl = Theme(name: "T")
        ohneWahl.bilder["title-background"] = jpeg
        #expect(ohneWahl.themeBild(fuer: titelfolie()) == nil)
    }

    @Test func inhaltsfolienJeBereich() {
        var t = Theme(name: "T", gestaltung: ["agenda-background": "image", "split-background-image": "image"])
        t.bilder["agenda-background"] = jpeg
        t.bilder["split-background-image"] = jpeg
        let agenda = Slide(id: "a", html: "<h2>Agenda</h2><ol><li>x</li></ol>", folienart: .agenda)
        let spalten = Slide(id: "s", html: #"<h2>T</h2><div class="columns-2-1"><div>a</div><div>b</div></div>"#)
        let inhalt = Slide(id: "i", html: "<h2>T</h2><p>x</p>")
        // The Agenda has no image in the Theme (only color and gradient).
        #expect(t.themeBild(fuer: agenda) == nil)
        // Free slides show no image of the Theme (ADR 0047).
        #expect(t.themeBild(fuer: spalten) == nil)
        #expect(t.themeBild(fuer: inhalt) == nil)
    }

    @Test func anzeigeUndExportKennenDieBilder() {
        let deck = Deck(sprache: "de", slides: [titelfolie()], theme: themeMitBild())
        #expect(deck.medienFuerAnzeige["theme-bilder/title-background.jpg"] == jpeg)
        let dateien = HTMLExport.dateien(fuer: deck)
        #expect(dateien["theme-bilder/title-background.jpg"] == jpeg)
        #expect(String(decoding: dateien["index.html"]!, as: UTF8.self).contains(#"src="theme-bilder/title-background.jpg""#))
    }

    @Test func duplikatUebernimmtDieBilder() throws {
        var b = ThemeBibliothek()
        var t = b.neu(name: "Eigen")
        t.bilder = ["title-background": jpeg]
        try b.speichere(t)
        #expect(try b.dupliziere(t.kennung, name: "Kopie").bilder == ["title-background": jpeg])
        #expect(b.theme(t.kennung)?.version == 2)
    }

    @Test func geladeneBilderOhneNeueVersion() throws {
        // The library stores images next to themes.json; on loading they come back without triggering an update.
        var b = ThemeBibliothek()
        let t = b.neu(name: "Eigen")
        b.setzeGeladeneBilder(["section-background": jpeg], fuer: t.kennung)
        #expect(b.theme(t.kennung)?.bilder == ["section-background": jpeg])
        #expect(b.theme(t.kennung)?.version == 1)
    }
}
