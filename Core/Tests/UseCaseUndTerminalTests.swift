import Foundation
import Testing
@testable import DevDeckCore

/// Weitere feste Themes: Use Case (Fallstudien, Architektur) und Terminal (Live-Coding).
@Suite("Use Case und Terminal")
struct UseCaseUndTerminalTests {
    @Test func inDerBibliothek() {
        #expect(Array(ThemeBibliothek.fest.map(\.kennung).prefix(4)) == [ThemeBibliothek.standardKennung, "editor", "usecase", "terminal"])
        #expect(Array(ThemeBibliothek.fest.map(\.name).prefix(4)) == ["Hell", "Dunkel", "Use Case", "Terminal"])
        for kennung in ["usecase", "terminal"] { #expect(ThemeBibliothek.istFest(kennung)) }
        // Papier ist durch Use Case ersetzt.
        #expect(!ThemeBibliothek.istFest("papier"))
    }

    @Test func useCaseSchlichtMitDickenRahmenUndHartemSchatten() {
        let u = ThemeBibliothek.usecase
        // Fette, enge Titel und kräftiger Text in SF Pro, nichts Dünnes.
        #expect(u.wert("font-heading").hasPrefix("\"Inter\""))
        #expect(u.wert("font-body").hasPrefix("\"Inter\""))
        #expect(u.wert("font-weight-heading") == "800")
        #expect(u.wert("size-base") == "48px")
        // Enge Zeilen: dicke Schrift braucht weniger Abstand.
        #expect(u.wert("line-height-text") == "1.3")
        // Leicht gelblicher Grund, Tinte für Text, Überschrift, Akzent und Rahmen: Akzente setzen die Rahmen.
        #expect(u.wert("color-background") == "#fbf4d6")
        #expect(!u.istDunkel)
        #expect(u.wert("color-accent") == u.wert("color-heading") && u.wert("color-border") == u.wert("color-heading"))
        #expect(u.wert("color-box-border") == u.wert("color-heading"))
        // Eckig, 6 px dicke Rahmen und Linien, harter Schatten, Callouts mit Rahmen.
        #expect(u.wert("radius") == "0px" && u.wert("radius-small") == "0px")
        #expect(u.wert("border-width") == "6px" && u.wert("line-width") == "6px" && u.wert("code-border-width") == "6px")
        #expect(u.wert("shadow-offset") == "12px")
        #expect(u.wert("callout-style") == CalloutStil.rahmen.wert)
        // Kästen ohne Füllung: die Fläche ist der Grund.
        #expect(u.wert("color-surface") == u.wert("color-background"))
        // Titel linksbündig unten, Titelfolie ohne Farbfläche.
        #expect(u.gestaltung("title-align") == "start" && u.gestaltung("title-valign") == "bottom")
        #expect(u.eigenerHintergrund("title-background") == .farbe("var(--color-background)"))
        #expect(u.version == 1)
    }

    @Test func terminalGruenModern() {
        let t = ThemeBibliothek.terminal
        #expect(t.wert("font-heading").hasPrefix("\"JetBrains Mono\""))
        #expect(t.wert("font-body").hasPrefix("\"Inter\""))
        #expect(t.wert("color-accent") == "#5fd38a")
        #expect(t.istDunkel)
        #expect(t.gestaltung("agenda-marker") == "❯")
        // Eckig wie ein Terminal, Callouts mit Streifen (Version 2).
        #expect(t.wert("radius") == "0px" && t.wert("radius-small") == "0px" && t.wert("callout-style") == CalloutStil.streifen.wert)
        #expect(t.version == 1)
    }

    @Test func namenUebersetzt() {
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(ThemeBibliothek.usecase.anzeigename == "Use Case")
            #expect(ThemeBibliothek.terminal.anzeigename == "Terminal")
        }
    }
}
