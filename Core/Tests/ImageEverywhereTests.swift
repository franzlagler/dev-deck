import Foundation
import Testing
@testable import DevDeckCore

/// Background image on all Folienarten, contrast always guaranteed (ADR 0015).
@Suite("Background image on all Folienarten")
struct ImageEverywhereTests {
    private let content = Slide(id: "i", html: "<h2>Inhalt</h2><p>Text</p>")
    private let split = Slide(id: "s", html: #"<h2>S</h2><div class="columns"><div><p>a</p></div><div><p>b</p></div></div>"#)
    private let agenda = Slide(id: "a", html: #"<h2>Agenda</h2><ol class="agenda"><li>Eins</li></ol>"#)
    private let statement = Slide(id: "st", html: "<h2>Aussage</h2>", slideType: .statement)

    /// A background image in the Theme exists only for title slide and Section; Statement and Agenda have color and gradient.
    @Test func imageInThemeOnlyForTitleSlideAndSection() {
        for name in ["title-background", "section-background"] {
            #expect(DesignSchema.option(name)?.selection.map(\.value) == ["color", "gradient", "image"], "\(name)")
        }
        for name in ["statement-background", "agenda-background"] {
            #expect(DesignSchema.option(name)?.selection.map(\.value) == ["color", "gradient"], "\(name)")
        }
        #expect(DesignSchema.option("agenda-background-image") == nil)
    }

    @Test func themeProvidesOnlyAtTitleSlideAndSectionAImageBefore() {
        // Earlier Themes with an image on Statement or Agenda no longer show it: the choice counts as a color.
        let t = Theme(name: "T", design: ["agenda-background-image": "image", "agenda-background": "image", "statement-background": "image"])
        for slide in [agenda, statement] { #expect(!t.providesImageBefore(for: slide), "\(slide.id)") }
        #expect(t.backgroundChoice("statement-background") == "color")
        #expect(t.backgroundChoice("agenda-background") == "color")
        for slide in [content, split, agenda, statement] { #expect(!Theme.standard.providesImageBefore(for: slide), "\(slide.id)") }
        // Free slides have no image in the Theme (ADR 0047): even stored values of older Themes show nothing.
        let alt = Theme(name: "T", design: ["content-background-image": "image", "split-background-image": "image"])
        #expect(!alt.providesImageBefore(for: content) && !alt.providesImageBefore(for: split))
        #expect(t.backgroundName(for: agenda).hasPrefix("Agenda: Color"))
    }

    @Test func noPlaceholderImageOnTheAgenda() {
        let t = Theme(name: "T", design: ["agenda-background": "image"])
        let deck = Deck(language: "de", slides: [agenda], theme: t)
        #expect(!SlidesScaffold.document(for: agenda, in: deck, placeholder: true).contains("placeholder"))
    }

    @Test func imageOnEverySlideWithoutFinding() {
        for slide in [content, split, agenda, statement] {
            var s = slide
            s.background = .image("welle.png")
            #expect(Rules.standard.check(s).isEmpty, "\(slide.id)")
        }
    }

    @Test func veilOverTheWholeSlide() {
        let css = Design.css(for: .standard)
        let opacity = Design.contentVeilOpacity(for: .standard)
        #expect(css.contains(#"section[aria-roledescription]:has(> img.background):not([data-image-plain]):not(:has(> .title-slide, > .section, > .statement))::after { content: ""; position: absolute; inset: 0; background: var(--color-background); opacity: \#(opacity); z-index: 0; pointer-events: none; }"#))
    }

    /// Blends the background color with opacity over white or black – like the browser in sRGB.
    private func mix(_ f: RGBColor, _ a: Double, over image: Int) -> RGBColor {
        func k(_ x: Int) -> Int { Int((a * Double(x) + (1 - a) * Double(image)).rounded()) }
        return RGBColor(red: k(f.red), green: k(f.green), blue: k(f.blue))
    }

    @Test(arguments: [Theme.standard,
                      Theme(name: "Dark", values: ["color-background": "#0e1116", "color-text": "#e6edf3", "color-text-muted": "#a2adb9",
                                                    "color-heading": "#ffffff", "color-link": "#7cc4ff", "color-surface": "#1a1f27"]),
                      Theme(name: "Accent", design: ["agenda-number-color": "accent"])])
    func veilHoldsInWorstCase(_ theme: Theme) {
        let a = Double(Design.contentVeilOpacity(for: theme))!
        let reason = RGBColor(css: theme.value("color-background"))!
        var requirements = [("color-text", 4.5), ("color-text-muted", 4.5), ("color-link", 4.5), ("color-heading", 3.0), ("color-border", 3.0)]
        if theme.design("agenda-number-color") == "accent" { requirements.append(("color-accent", 4.5)) }
        for image in [0, 255] {
            let bottom = mix(reason, a, over: image)
            for (token, minimum) in requirements {
                #expect(RGBColor(css: theme.value(token))!.contrast(to: bottom) >= minimum, "\(theme.name): \(token) über \(image)")
            }
        }
    }

    @Test func statementWithVeilOnASlideImage() {
        let veil = Design.css(for: Theme(name: "T"))
        #expect(veil.contains("section[aria-roledescription]:has(> img.background):not([data-image-plain]) > .statement::before { content: \"\"; position: absolute; inset: 0;"))
    }

    @Test func sampleSlideWithImageForEachRange() {
        for range in DesignSchema.ranges {
            let slide = DesignSchema.sampleSlide(for: range, withBackgroundImage: true)
            #expect(slide.background?.kind == .image, "\(range)")
            #expect(Rules.standard.check(Deck(language: "de", slides: [slide])).isEmpty, "\(range)")
        }
    }
}
