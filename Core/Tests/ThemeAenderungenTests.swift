import Foundation
import Testing
@testable import DevDeckCore

/// Entwicklermodus: Die mitgelieferten Themes lassen sich vorübergehend ändern (ADR 0060). Gespeichert wird nur der Unterschied
/// zum Original; danach sind sie wieder gesperrt, die Änderungen gelten weiter, bis sie in den Quelltext übernommen sind.
@Suite("Änderungen an mitgelieferten Themes")
struct ThemeAenderungenTests {
    private var hell: Theme { ThemeBibliothek.festeOriginale[0] }

    private func geaendert(_ aenderung: (inout Theme) -> Void) -> Theme {
        var t = hell
        aenderung(&t)
        return t
    }

    @Test func nurDerUnterschiedWirdGespeichert() {
        var a = ThemeAenderungen()
        a.speichere(geaendert { $0.werte["color-accent"] = "#0050a0" }, original: hell)
        #expect(a.nachKennung[hell.kennung]?.werte == ["color-accent": "#0050a0"])
        #expect(a.nachKennung[hell.kennung]?.gestaltung.isEmpty == true)
    }

    @Test func gleichesThemeLoeschtDenEintrag() {
        var a = ThemeAenderungen()
        a.speichere(geaendert { $0.werte["color-accent"] = "#0050a0" }, original: hell)
        a.speichere(hell, original: hell)
        #expect(a.nachKennung[hell.kennung] == nil)
    }

    @Test func gestaltungUndEntfernteWerte() {
        var a = ThemeAenderungen()
        let neu = geaendert {
            $0.gestaltungswerte["title-align"] = "center"
            $0.werte["color-info"] = nil
        }
        a.speichere(neu, original: hell)
        let e = a.nachKennung[hell.kennung]
        #expect(e?.gestaltung == ["title-align": "center"])
        #expect(e?.entfernt == ["color-info"])
    }

    @Test func angewandtGibtDasGeaenderteTheme() {
        var a = ThemeAenderungen()
        let neu = geaendert {
            $0.werte["color-accent"] = "#0050a0"
            $0.werte["color-info"] = nil
            $0.gestaltungswerte["title-align"] = "center"
        }
        a.speichere(neu, original: hell)
        let t = a.angewandt(auf: hell)
        #expect(t.werte["color-accent"] == "#0050a0")
        #expect(t.werte["color-info"] == nil)
        #expect(t.gestaltungswerte["title-align"] == "center")
        // Alles andere bleibt, auch Kennung, Name und Version.
        #expect(t.werte["color-text"] == hell.werte["color-text"] && t.kennung == hell.kennung)
    }

    /// Decks mit einer Kopie des Themes bekommen die Änderung als Update angeboten: Jede Änderung hebt die Version.
    @Test func jedeAenderungHebtDieVersion() {
        var a = ThemeAenderungen()
        a.speichere(geaendert { $0.werte["color-accent"] = "#0050a0" }, original: hell)
        #expect(a.angewandt(auf: hell).version == hell.version + 1)
        a.speichere(geaendert { $0.werte["color-accent"] = "#004a94" }, original: hell)
        #expect(a.angewandt(auf: hell).version == hell.version + 2)
    }

    @Test func andereThemesBleibenUnberuehrt() {
        var a = ThemeAenderungen()
        a.speichere(geaendert { $0.werte["color-accent"] = "#0050a0" }, original: hell)
        let dunkel = ThemeBibliothek.festeOriginale[1]
        #expect(a.angewandt(auf: dunkel) == dunkel)
    }

    @Test func zuruecksetzen() {
        var a = ThemeAenderungen()
        a.speichere(geaendert { $0.werte["color-accent"] = "#0050a0" }, original: hell)
        a.setzeZurueck(hell.kennung)
        #expect(a.angewandt(auf: hell) == hell)
    }

    @Test func bibliothekZeigtDieAenderungen() {
        var a = ThemeAenderungen()
        a.speichere(geaendert { $0.werte["color-accent"] = "#0050a0" }, original: hell)
        ThemeUeberschreibungen.$ersatz.withValue(a) {
            #expect(ThemeBibliothek().theme(hell.kennung)?.werte["color-accent"] == "#0050a0")
            #expect(ThemeBibliothek.fest.count == ThemeBibliothek.festeOriginale.count)
        }
        #expect(ThemeBibliothek().theme(hell.kennung) == hell)
    }

    @Test func festeThemesBleibenFuerDieBibliothekGesperrt() {
        var b = ThemeBibliothek()
        #expect(throws: ThemeBibliothekFehler.standardUnveraenderlich) { try b.speichere(hell) }
    }

    @Test func kopiertextListetDieAenderungen() {
        var a = ThemeAenderungen()
        a.speichere(geaendert {
            $0.werte["color-accent"] = "#0050a0"
            $0.gestaltungswerte["title-align"] = "center"
        }, original: hell)
        let text = a.kopiertext()
        #expect(text.contains("Hell"))
        #expect(text.contains("\"color-accent\": \"#0050a0\""))
        #expect(text.contains("\"title-align\": \"center\""))
        #expect(ThemeAenderungen().kopiertext().isEmpty)
    }

    @Test func ueberstehtDasSpeichern() throws {
        var a = ThemeAenderungen()
        a.speichere(geaendert { $0.werte["color-accent"] = "#0050a0" }, original: hell)
        #expect(try ThemeAenderungen(daten: a.daten) == a)
    }
}
