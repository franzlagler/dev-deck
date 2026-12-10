import Foundation
import Testing
@testable import DevDeckCore

/// Themes for designers: Studio (white space, large titles, one strong accent) and Weich (rounded, pastel).
@Suite("Studio und Weich")
struct StudioUndWeichTests {
    @Test func inDerBibliothek() {
        #expect(ThemeBibliothek.fest.map(\.kennung).suffix(3) == ["studio", "weich", "signal"])
        for kennung in ["studio", "weich"] { #expect(ThemeBibliothek.istFest(kennung)) }
    }

    @Test func studioMitGrossenEngenTiteln() {
        let s = ThemeBibliothek.studio
        #expect(s.wert("font-heading").hasPrefix("\"Inter\""))
        #expect(s.wert("font-weight-heading") == "800")
        #expect(s.wert("letter-spacing-heading") == "-0.03em")
        #expect(s.gestaltung("title-size") == "4xl" && s.gestaltung("title-valign") == "bottom")
        // Surfaces instead of borders: boxes are delimited only by their surface.
        #expect(s.wert("border-width") == "0px")
        #expect(!s.istDunkel)
    }

    @Test func weichGerundet() {
        let w = ThemeBibliothek.weich
        #expect(w.wert("font-heading").hasPrefix("\"Inter\""))
        #expect(w.wert("radius") == "24px")
        #expect(w.wert("border-width") == "0px")
        #expect(w.gestaltung("title-align") == "center")
        #expect(!w.istDunkel)
    }

    @Test func namenUebersetzt() {
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(ThemeBibliothek.studio.anzeigename == "Studio")
            #expect(ThemeBibliothek.weich.anzeigename == "Soft")
        }
    }
}
