import Testing
@testable import DevDeckCore

/// Signal: a built-in Theme made from the custom Theme of the same name (ADR 0079).
@Suite("Signal")
struct SignalTests {
    @Test func inDerBibliothekNachWeich() {
        #expect(ThemeBibliothek.mitgeliefert.map(\.kennung) == ["editor", "usecase", "terminal", "studio", "weich", "signal"])
        #expect(ThemeBibliothek.istFest("signal"))
        #expect(ThemeBibliothek.signal.name == "Signal" && ThemeBibliothek.signal.version == 1)
    }

    @Test func werteDesEigenenThemes() {
        let s = ThemeBibliothek.signal
        #expect(s.wert("color-background") == "#F6F8FE".lowercased() || s.wert("color-background") == "#f6f8fe")
        #expect(s.wert("color-accent") == "#2624f9")
        #expect(s.wert("font-heading").hasPrefix("\"Inter Tight\""))
        #expect(s.wert("font-body").hasPrefix("\"Inter\"") && s.wert("font-code").hasPrefix("\"JetBrains Mono\""))
        #expect(s.wert("size-base") == "36px" && s.wert("size-scale") == "1.333")
        #expect(s.wert("border-width") == "10px" && s.wert("line-width") == "10px" && s.wert("code-border-width") == "8px")
        #expect(s.wert("radius") == "16px" && s.wert("radius-small") == "8px")
        #expect(s.wert("table-lines-weight") == TabellenLinienstaerke.alle.wert)
        #expect(s.gestaltung("title-valign") == "top" && s.gestaltung("section-valign") == "top")
        #expect(s.gestaltung("agenda-numbers") == "leading-zero" && s.gestaltung("agenda-number-size") == "lg")
    }

    @Test func interTightIstMitgeliefert() {
        #expect((Schriften.alle["schriften/InterTight.ttf"]?.count ?? 0) > 100_000)
        #expect(Schriften.alle["schriften/OFL-InterTight.txt"] != nil)
        #expect(FolienGeruest.folienStil.contains(#"font-family: "Inter Tight"; src: url("schriften/InterTight.ttf")"#))
    }

    @Test func titelfolieMitWellenbild() {
        let s = ThemeBibliothek.signal
        #expect(s.gestaltung("title-background") == "image" && s.gestaltung("title-image-soften") == "off")
        #expect(s.gestaltung("title-image-color") == "light")
        #expect((s.bilder["title-background"]?.count ?? 0) > 100_000)
        // The Section sits on the same image as the Titelfolie.
        #expect(s.gestaltung("section-background") == "image" && s.gestaltung("section-image-color") == "light")
        #expect(s.bilder["section-background"] == s.bilder["title-background"])
    }
}
