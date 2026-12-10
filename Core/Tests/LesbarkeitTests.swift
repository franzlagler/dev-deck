import Foundation
import Testing
@testable import DevDeckCore

/// „Lesbarkeit“ of a background image as a single choice: toned down, light or dark text color, or title in a box.
/// It combines toning down the image, text color on the image and box (ADR 0029, ADR 0030).
@Suite("Lesbarkeit")
struct LegibilityTests {
    private func titleSlide(_ background: Background? = .image("foto.png")) -> Slide {
        Slide(id: "t", html: "<hgroup><h2>Titel</h2><p>Untertitel</p></hgroup>", background: background, slideType: .titleSlide)
    }

    private func contentSlide() -> Slide {
        Slide(id: "i", html: "<h2>Titel</h2><p>Text</p>", background: .image("foto.png"))
    }

    private func deck(_ slide: Slide, image: Data = ImageAndTextTests.image(links: 0.05, right: 0.05),
                      theme: Theme = ThemeLibrary.light) -> Deck {
        Deck(language: "de", slides: [slide], media: ["foto.png": image], theme: theme)
    }

    // MARK: Lesen

    @Test func fromTheSettingsTheSlide() {
        let theme = ThemeLibrary.light
        // As in the Theme: the Theme tones it down.
        #expect(deck(titleSlide()).legibility(for: titleSlide()) == .faded)
        var s = titleSlide(); s.imageFade = false; s.imageTextColor = .light
        #expect(deck(s, theme: theme).legibility(for: s) == .light)
        s.imageTextColor = .dark
        #expect(deck(s, theme: theme).legibility(for: s) == .dark)
    }

    @Test func automaticallyIsOnTheComputedColorMapped() {
        var s = titleSlide(); s.imageFade = false
        // Dark image: Automatisch gives light text, a light image dark text.
        #expect(deck(s).legibility(for: s) == .light)
        #expect(deck(s, image: ImageAndTextTests.image(links: 0.97, right: 0.97)).legibility(for: s) == .dark)
    }

    @Test func boxExistsEsOnlyOnSlidesWithTitleInBox() {
        let box = titleSlide().withTitleInBox(true)
        #expect(deck(box).legibility(for: box) == .box)
        // A content slide has no box as a choice.
        #expect(contentSlide().offer == [.faded, .light, .dark])
        #expect(titleSlide().offer == [.faded, .light, .dark, .box])
    }

    @Test func withoutImageNoLegibility() {
        let s = titleSlide(nil)
        #expect(deck(s).legibility(for: s) == nil)
    }

    // MARK: Setzen

    @Test func lightFontSwitchesTheVeilFrom() {
        let s = titleSlide().withLegibility(.light, in: ThemeLibrary.light)
        #expect(s.imageFade == false)
        #expect(s.imageTextColor == .light)
        #expect(!s.titleInBox)
    }

    @Test func whatTheThemeMatchesStaysEmpty() {
        // Light tones down: „Abgeschwächt“ is the Theme, so not a value of its own.
        var s = titleSlide(); s.imageFade = false; s.imageTextColor = .dark
        let back = s.withLegibility(.faded, in: ThemeLibrary.light)
        #expect(back.imageFade == nil)
        #expect(back.imageTextColor == nil)
        #expect(!back.deviatesFromTheThemeFrom)
    }

    @Test func themeWithoutVeilAndWithAutomatically() {
        var theme = ThemeLibrary.light
        theme.designValues["title-image-soften"] = "off"
        let s = titleSlide().withLegibility(.light, in: theme)
        // The veil is already off in the Theme; only the color differs (the Theme takes Automatisch).
        #expect(s.imageFade == nil)
        #expect(s.imageTextColor == .light)
        #expect(s.deviatesFromTheThemeFrom)
    }

    @Test func boxSwitchesVeilFromAndSetsTheClassName() {
        let s = titleSlide().withLegibility(.box, in: ThemeLibrary.light)
        #expect(s.titleInBox)
        #expect(s.imageFade == false)
        #expect(s.imageTextColor == nil)
        // A different choice removes the box again.
        let light = s.withLegibility(.light, in: ThemeLibrary.light)
        #expect(!light.titleInBox)
        #expect(light.html == titleSlide().html)
    }

    // MARK: Deviation and reset

    @Test func deviationAndReset() {
        let original = titleSlide()
        #expect(!original.deviatesFromTheThemeFrom)
        for choice in [Legibility.light, .dark, .box] {
            let changed = original.withLegibility(choice, in: ThemeLibrary.light)
            #expect(changed.deviatesFromTheThemeFrom, "\(choice)")
            #expect(changed.withLegibilityOfTheThemes() == original, "\(choice)")
        }
    }

    // MARK: Namen

    @Test func namesTranslated() {
        #expect(Legibility.allCases.map(\.name) == ["Abgeschwächt", "Hell auf Bild", "Dunkel auf Bild", "Im Kasten"])
        let en = Localization.$overwritten.withValue("en") { Legibility.allCases.map(\.name) }
        #expect(en == ["Softened", "Light on image", "Dark on image", "In a box"])
    }
}
