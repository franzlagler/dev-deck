import Foundation
import Testing
@testable import DevDeckCore

/// „Lesbarkeit“ eines Hintergrundbilds als eine Wahl: abgeschwächt, helle oder dunkle Textfarbe oder Titel im Kasten.
/// Sie fasst Bild abschwächen, Textfarbe auf Bild und Kasten zusammen (ADR 0029, ADR 0030).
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
        // Wie im Theme: Das Theme schwächt ab.
        #expect(deck(titelfolie()).lesbarkeit(fuer: titelfolie()) == .abgeschwaecht)
        var s = titelfolie(); s.bildAbschwaechen = false; s.bildTextfarbe = .hell
        #expect(deck(s, theme: theme).lesbarkeit(fuer: s) == .hell)
        s.bildTextfarbe = .dunkel
        #expect(deck(s, theme: theme).lesbarkeit(fuer: s) == .dunkel)
    }

    @Test func automatischWirdAufDieErrechneteFarbeAbgebildet() {
        var s = titelfolie(); s.bildAbschwaechen = false
        // Dunkles Bild: Automatisch ergibt helle Schrift, helles Bild dunkle.
        #expect(deck(s).lesbarkeit(fuer: s) == .hell)
        #expect(deck(s, bild: BildUndTextTests.bild(links: 0.97, rechts: 0.97)).lesbarkeit(fuer: s) == .dunkel)
    }

    @Test func kastenGibtEsNurAufFolienMitTitelImKasten() {
        let kasten = titelfolie().mitTitelImKasten(true)
        #expect(deck(kasten).lesbarkeit(fuer: kasten) == .kasten)
        // Eine Inhaltsfolie hat keinen Kasten als Wahl.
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
        // Hell schwächt ab: „Abgeschwächt“ ist das Theme, also kein eigener Wert.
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
        // Der Schleier ist im Theme schon aus; nur die Farbe weicht ab (das Theme nimmt Automatisch).
        #expect(s.bildAbschwaechen == nil)
        #expect(s.bildTextfarbe == .hell)
        #expect(s.weichtVomThemeAb)
    }

    @Test func kastenSchaltetSchleierAusUndSetztDieKlasse() {
        let s = titelfolie().mitLesbarkeit(.kasten, in: ThemeBibliothek.hell)
        #expect(s.titelImKasten)
        #expect(s.bildAbschwaechen == false)
        #expect(s.bildTextfarbe == nil)
        // Eine andere Wahl nimmt den Kasten wieder weg.
        let hell = s.mitLesbarkeit(.hell, in: ThemeBibliothek.hell)
        #expect(!hell.titelImKasten)
        #expect(hell.html == titelfolie().html)
    }

    // MARK: Abweichung und Zurücksetzen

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
