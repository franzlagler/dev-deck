import Testing
@testable import DevDeckCore

/// Signal: a built-in Theme made from the custom Theme of the same name (ADR 0079).
@Suite("Signal")
struct SignalTests {
    @Test func inTheLibraryBySoft() {
        #expect(ThemeLibrary.bundled.map(\.identifier) == ["editor", "usecase", "terminal", "studio", "soft", "signal"])
        #expect(ThemeLibrary.isFixed("signal"))
        #expect(ThemeLibrary.signal.name == "Signal" && ThemeLibrary.signal.version == 1)
    }

    @Test func valuesOfTheOwnThemes() {
        let s = ThemeLibrary.signal
        #expect(s.value("color-background") == "#F6F8FE".lowercased() || s.value("color-background") == "#f6f8fe")
        #expect(s.value("color-accent") == "#2624f9")
        #expect(s.value("font-heading").hasPrefix("\"Inter Tight\""))
        #expect(s.value("font-body").hasPrefix("\"Inter\"") && s.value("font-code").hasPrefix("\"JetBrains Mono\""))
        #expect(s.value("size-base") == "36px" && s.value("size-scale") == "1.333")
        #expect(s.value("border-width") == "10px" && s.value("line-width") == "10px" && s.value("code-border-width") == "8px")
        #expect(s.value("radius") == "16px" && s.value("radius-small") == "8px")
        #expect(s.value("table-lines-weight") == TablesLineWidth.all.value)
        #expect(s.design("title-valign") == "top" && s.design("section-valign") == "top")
        #expect(s.design("agenda-numbers") == "leading-zero" && s.design("agenda-number-size") == "lg")
    }

    @Test func interTightIsBundled() {
        #expect((Fonts.all["schriften/InterTight.ttf"]?.count ?? 0) > 100_000)
        #expect(Fonts.all["schriften/OFL-InterTight.txt"] != nil)
        #expect(SlidesScaffold.slidesStyle.contains(#"font-family: "Inter Tight"; src: url("schriften/InterTight.ttf")"#))
    }

    @Test func titleSlideWithWaveImage() {
        let s = ThemeLibrary.signal
        #expect(s.design("title-background") == "image" && s.design("title-image-soften") == "off")
        #expect(s.design("title-image-color") == "light")
        #expect((s.images["title-background"]?.count ?? 0) > 100_000)
        // The Section sits on the same image as the Titelfolie.
        #expect(s.design("section-background") == "image" && s.design("section-image-color") == "light")
        #expect(s.images["section-background"] == s.images["title-background"])
    }
}
