import Foundation
import Testing
@testable import DevDeckCore

/// Eine gerahmte Folie überschreibt einzelne Gestaltungsoptionen des Themes (ADR 0054).
@Suite("Format der Folie")
struct SlideFormatTests {
    private let titel = Slide(id: "t", html: "<h2>Titel</h2>", folienart: .titelfolie)
    private func mit(_ folie: Slide, _ werte: [String: String]) -> Slide { var s = folie; s.gestaltung = werte; return s }

    // MARK: Speicher

    @Test func wirdImPackageGespeichert() throws {
        let a = mit(titel, ["title-align": "start", "title-size": "2xl"])
        let b = Slide(id: "b", html: "<h2>B</h2>")
        let deck = Deck(sprache: "de", slides: [a, b])
        let geladen = try Deck(package: deck.package())
        #expect(geladen.slides[0].gestaltung == ["title-align": "start", "title-size": "2xl"])
        #expect(geladen.slides[1].gestaltung.isEmpty)
        #expect(geladen == deck)
    }

    @Test func ohneUeberschreibungenBleibtDasPackageWieBisher() throws {
        let manifest = try #require(Deck(sprache: "de", slides: [titel]).package().fileWrappers?["manifest.json"]?.regularFileContents)
        #expect(!String(decoding: manifest, as: UTF8.self).contains("gestaltung"))
    }

    // MARK: Welche Optionen

    @Test func nurDieOptionenDerFolienartSindUeberschreibbar() {
        let titelfolie = GestaltungsSchema.ueberschreibbar(fuer: .titelfolie).map(\.name)
        #expect(titelfolie == ["title-align", "title-valign", "title-size", "title-weight", "subtitle-color", "subtitle-font"])
        let agenda = GestaltungsSchema.ueberschreibbar(fuer: .agenda).map(\.name)
        #expect(agenda.contains("agenda-direction") && agenda.contains("agenda-number-size") && !agenda.contains("title-align"))
        #expect(GestaltungsSchema.ueberschreibbar(fuer: .standard).isEmpty)
    }

    @Test func derHintergrundBleibtEineEigeneEigenschaft() {
        for art in [Folienart.titelfolie, .section, .statement, .agenda] {
            let namen = GestaltungsSchema.ueberschreibbar(fuer: art).map(\.name)
            #expect(!namen.contains { $0.hasSuffix("-background") || $0.contains("-image-") || $0.hasSuffix("-background-image") }, "\(art)")
        }
    }

    // MARK: Theme der Folie

    @Test func dasThemeDerFolieHatDieUeberschreibungen() {
        let folie = mit(titel, ["title-align": "start"])
        #expect(Theme.standard.gestaltung("title-align") == "center")
        #expect(Theme.standard.fuer(folie).gestaltung("title-align") == "start")
        // Das Theme des Decks bleibt unverändert; andere Optionen auch.
        #expect(Theme.standard.fuer(folie).gestaltung("title-size") == Theme.standard.gestaltung("title-size"))
    }

    @Test func ungueltigesWirdIgnoriert() {
        let folie = mit(titel, ["title-align": "diagonal",            // Wert nicht in der Auswahl
                                "agenda-direction": "horizontal",     // andere Folienart
                                "title-background": "image",          // Hintergrund ist eine eigene Eigenschaft
                                "gibt-es-nicht": "x"])
        #expect(Theme.standard.fuer(folie) == Theme.standard)
    }

    @Test func freieFolieHatKeineUeberschreibungen() {
        let frei = mit(Slide(id: "f", html: "<h2>F</h2>"), ["title-align": "start"])
        #expect(Theme.standard.fuer(frei) == Theme.standard)
    }

    @Test func gesetzteWerteListetDieWirksamen() {
        let folie = mit(titel, ["title-align": "start", "agenda-direction": "horizontal", "title-size": "9xl"])
        #expect(folie.wirksamesFormat == ["title-align": "start"])
    }

    // MARK: Darstellung

    @Test func dieVorschauNimmtDasThemeDerFolie() {
        let folie = mit(titel, ["title-align": "start"])
        let deck = Deck(sprache: "de", slides: [folie])
        let html = FolienGeruest.dokument(fuer: folie, in: deck)
        #expect(html.contains(Gestaltung.css(fuer: Theme.standard.fuer(folie))))
        #expect(!html.contains(Gestaltung.css(fuer: Theme.standard)))
    }

    @Test func derExportBegrenztSeineRegelnAufDieFolie() {
        let a = mit(titel, ["title-align": "start"])
        let b = Slide(id: "b", html: "<h2>Titel</h2>", folienart: .titelfolie)
        let deck = Deck(sprache: "de", slides: [a, b])
        let css = Gestaltung.folienCss(fuer: deck)
        #expect(css.contains(#"section[aria-roledescription][data-format="1"] .title-slide {"#))
        #expect(!css.contains(#"data-format="2""#))
        #expect(Gestaltung.folienCss(fuer: Deck(sprache: "de", slides: [b])).isEmpty)
        #expect(Hintergrund.formatAttribut(fuer: a, nummer: 1) == #" data-format="1""#)
        #expect(Hintergrund.formatAttribut(fuer: b, nummer: 2) == "")
    }

    @Test func derExportTraegtAttributUndRegel() throws {
        let a = mit(titel, ["title-align": "start"])
        let deck = Deck(sprache: "de", slides: [a, Slide(id: "b", html: "<h2>Titel</h2>", folienart: .titelfolie)])
        let dateien = HTMLExport.dateien(fuer: deck)
        let index = String(decoding: try #require(dateien["index.html"]), as: UTF8.self)
        let stil = String(decoding: try #require(dateien["stil.css"]), as: UTF8.self)
        #expect(index.contains(#"data-format="1""#) && !index.contains(#"data-format="2""#))
        #expect(stil.contains(#"section[aria-roledescription][data-format="1"] .title-slide {"#))
    }
}

@Suite("Vorschau beim Zoomen")
struct VorschauZoomTests {
    @Test func schriftBleibtBeimZoomenInForm() {
        let folie = Slide(id: "a", html: "<h2>A</h2>")
        let html = FolienGeruest.dokument(fuer: folie, in: Deck(sprache: "de", slides: [folie]))
        #expect(html.contains("html { text-rendering: geometricPrecision; }"))
    }
}
