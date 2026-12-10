import Foundation
import Testing
@testable import DevDeckCore

/// Backgrounds of the title slide in Terminal, Studio and Weich; Section has the same one (ADR 0053, 0073).
@Suite("Title backgrounds of the themes")
struct TitleBackgroundsTests {
    private func titleSlide() -> Slide {
        Slide(id: "t", html: "<hgroup><h2>Accessible slides for developers</h2><p>Written in HTML and CSS</p></hgroup>", slideType: .titleSlide)
    }

    private func section() -> Slide {
        Slide(id: "s", html: "<hgroup><p>Part one</p><h2>Why accessibility matters</h2></hgroup>", slideType: .section)
    }

    // MARK: Terminal and Studio: image

    @Test(arguments: [ThemeLibrary.terminal, ThemeLibrary.studio])
    func imageForTitleSlideAndSection(theme: Theme) throws {
        for range in ["title", "section"] {
            #expect(theme.design("\(range)-background") == "image", "\(theme.name) \(range)")
            #expect(theme.design("\(range)-image-soften") == "off", "\(theme.name) \(range)")
            let data = try #require(theme.images["\(range)-background"], "\(theme.name) \(range)")
            // JPEG, at most 2560 px wide (ADR 0028) and not large.
            #expect(data.prefix(2) == Data([0xFF, 0xD8]))
            #expect(data.count < 400_000)
        }
        // Statement and Agenda stay with the color (ADR 0053).
        #expect(theme.design("statement-background") == "color")
        #expect(theme.images.keys.sorted() == ["section-background", "title-background"])
    }

    @Test(arguments: [ThemeLibrary.terminal, ThemeLibrary.studio])
    func textOnImageReadable(theme: Theme) throws {
        for slide in [titleSlide(), section()] {
            let deck = Deck(language: "en", slides: [slide], theme: theme)
            let color = try #require(deck.textColorOnImage(for: slide), "\(theme.name) \(slide.id)")
            let contrast = try #require(deck.contrastOnImage(for: slide, color: color))
            #expect(contrast >= 4.5, "\(theme.name) \(slide.id): \(contrast)")
            // An unchanged image always gets the note “Check yourself” (ADR 0029); there is no violation.
            let findings = Rules.standard.check(deck).filter { $0.rule == .textOnImage }
            #expect(findings.allSatisfy { $0.step == .toCheck }, "\(theme.name) \(slide.id)")
        }
    }

    @Test func terminalLightFontStudioDark() throws {
        let t = Deck(language: "en", slides: [titleSlide()], theme: ThemeLibrary.terminal)
        #expect(t.textColorOnImage(for: titleSlide()) == ThemeLibrary.terminal.lightAndDark.light)
        let s = Deck(language: "en", slides: [titleSlide()], theme: ThemeLibrary.studio)
        #expect(s.textColorOnImage(for: titleSlide()) == ThemeLibrary.studio.lightAndDark.dark)
    }

    // MARK: Soft: gradient

    @Test func softStrongerGradientInThemeColors() throws {
        let w = ThemeLibrary.soft
        let gradient = Background.gradient("var(--color-accent)", "var(--color-info)", direction: .diagonal)
        #expect(w.ownBackground("title-background") == gradient)
        #expect(w.ownBackground("section-background") == gradient)
        // White text: at every point of the gradient at least 4.5 : 1.
        #expect(try #require(gradient.fontColors(for: w)) == .onAccent)
        #expect(try #require(gradient.contrast(for: w)) >= 4.5)
        #expect(w.images.isEmpty)
    }

    @Test func remainingRangesUnchanged() {
        for theme in [ThemeLibrary.terminal, ThemeLibrary.studio, ThemeLibrary.soft] {
            #expect(theme.ownBackground("statement-background") == .color("var(--color-background)"), "\(theme.name)")
            #expect(theme.version == 1, "\(theme.name)")
        }
    }
}
