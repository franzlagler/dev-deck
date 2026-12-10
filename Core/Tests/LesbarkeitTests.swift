import Foundation
import Testing
@testable import DevDeckCore

/// „Lesbarkeit“ of a background image as a single choice: toned down, light or dark text color, or title in a box.
/// It combines toning down the image, text color on the image and box (ADR 0029, ADR 0030).
@Suite("Lesbarkeit")
struct LesbarkeitTests {
    private func titelfolie(_ hintergrund: Hintergrund? = .bild("foto.png")) -> Slide {
        Slide(id: "t", html: "<hgroup><h2>Titel</h2><p>Untertitel</p></hgroup>", hintergrund: hintergrund, folienart: .titelfolie)
    }

    private func inhaltsfolie() -> Slide {
        Slide(id: "i", html: "<h2>Titel</h2><p>Text</p>", hintergrund: .bild("foto.png"))
    }

    private func deck(_ slide: Slide, bild: Data = BildUndTextTests.bild(links: 0.05, rechts: 0.05),
                      theme: Theme = ThemeBibliothek.hell) -> Deck {
        Deck(sprache: "de", slides: [slide], medien: ["foto.png": bild], theme: theme)
    }

    // MARK: Lesen

    @Test func ausDenEinstellungenDerFolie() {
        let theme = ThemeBibliothek.hell
        // As in the Theme: the Theme tones it down.
        #expect(deck(titelfolie()).lesbarkeit(fuer: titelfolie()) == .abgeschwaecht)
        var s = titelfolie(); s.bildAbschwaechen = false; s.bildTextfarbe = .hell
        #expect(deck(s, theme: theme).lesbarkeit(fuer: s) == .hell)
        s.bildTextfarbe = .dunkel
        #expect(deck(s, theme: theme).lesbarkeit(fuer: s) == .dunkel)
    }

    @Test func automatischWirdAufDieErrechneteFarbeAbgebildet() {
        var s = titelfolie(); s.bildAbschwaechen = false
        // Dark image: Automatisch gives light text, a light image dark text.
        #expect(deck(s).lesbarkeit(fuer: s) == .hell)
        #expect(deck(s, bild: BildUndTextTests.bild(links: 0.97, rechts: 0.97)).lesbarkeit(fuer: s) == .dunkel)
    }

    @Test func kastenGibtEsNurAufFolienMitTitelImKasten() {
        let kasten = titelfolie().mitTitelImKasten(true)
        #expect(deck(kasten).lesbarkeit(fuer: kasten) == .kasten)
        // A content slide has no box as a choice.
        #expect(inhaltsfolie().angebot == [.abgeschwaecht, .hell, .dunkel])
        #expect(titelfolie().angebot == [.abgeschwaecht, .hell, .dunkel, .kasten])
    }

    @Test func ohneBildKeineLesbarkeit() {
        let s = titelfolie(nil)
        #expect(deck(s).lesbarkeit(fuer: s) == nil)
    }

    // MARK: Setzen

    @Test func helleSchriftSchaltetDenSchleierAus() {
        let s = titelfolie().mitLesbarkeit(.hell, in: ThemeBibliothek.hell)
        #expect(s.bildAbschwaechen == false)
        #expect(s.bildTextfarbe == .hell)
        #expect(!s.titelImKasten)
    }

    @Test func wasDemThemeEntsprichtBleibtLeer() {
        // Light tones down: „Abgeschwächt“ is the Theme, so not a value of its own.
        var s = titelfolie(); s.bildAbschwaechen = false; s.bildTextfarbe = .dunkel
        let zurueck = s.mitLesbarkeit(.abgeschwaecht, in: ThemeBibliothek.hell)
        #expect(zurueck.bildAbschwaechen == nil)
        #expect(zurueck.bildTextfarbe == nil)
        #expect(!zurueck.weichtVomThemeAb)
    }

    @Test func themeOhneSchleierUndMitAutomatisch() {
        var theme = ThemeBibliothek.hell
        theme.gestaltungswerte["title-image-soften"] = "off"
        let s = titelfolie().mitLesbarkeit(.hell, in: theme)
        // The veil is already off in the Theme; only the color differs (the Theme takes Automatisch).
        #expect(s.bildAbschwaechen == nil)
        #expect(s.bildTextfarbe == .hell)
        #expect(s.weichtVomThemeAb)
    }

    @Test func kastenSchaltetSchleierAusUndSetztDieKlasse() {
        let s = titelfolie().mitLesbarkeit(.kasten, in: ThemeBibliothek.hell)
        #expect(s.titelImKasten)
        #expect(s.bildAbschwaechen == false)
        #expect(s.bildTextfarbe == nil)
        // A different choice removes the box again.
        let hell = s.mitLesbarkeit(.hell, in: ThemeBibliothek.hell)
        #expect(!hell.titelImKasten)
        #expect(hell.html == titelfolie().html)
    }

    // MARK: Deviation and reset

    @Test func abweichungUndZuruecksetzen() {
        let original = titelfolie()
        #expect(!original.weichtVomThemeAb)
        for wahl in [Lesbarkeit.hell, .dunkel, .kasten] {
            let geaendert = original.mitLesbarkeit(wahl, in: ThemeBibliothek.hell)
            #expect(geaendert.weichtVomThemeAb, "\(wahl)")
            #expect(geaendert.mitLesbarkeitDesThemes() == original, "\(wahl)")
        }
    }

    // MARK: Namen

    @Test func namenUebersetzt() {
        #expect(Lesbarkeit.allCases.map(\.name) == ["Abgeschwächt", "Hell auf Bild", "Dunkel auf Bild", "Im Kasten"])
        let en = Lokalisierung.$ueberschrieben.withValue("en") { Lesbarkeit.allCases.map(\.name) }
        #expect(en == ["Softened", "Light on image", "Dark on image", "In a box"])
    }
}
