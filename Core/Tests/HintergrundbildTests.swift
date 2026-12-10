import Foundation
import Testing
@testable import DevDeckCore

@Suite("Background image")
struct BackgroundImageTests {
    private let image = #"<img class="background" src="medien/welle.png" alt="">"#

    private func findings(_ slide: Slide) -> [Finding] {
        Rules.standard.check(slide).filter { $0.rule == .background }
    }

    @Test func backgroundHTMLFromTheMedium() {
        var deck = Deck(language: "de", slides: [])
        deck.addMediumAdd(fileName: "welle.png", data: Data([1]))
        deck.setTextAlternative(TextAlternative(text: "Wellen"), forMedium: "welle.png")
        // Always decorative, even if the medium has a text alternative.
        #expect(deck.backgroundHTML(forMedium: "welle.png") == image)
    }

    private func slide(_ html: String, _ background: Background?) -> Slide {
        Slide(id: "s", html: html, background: background)
    }

    @Test func onTitleSlideAndSectionAllowed() {
        #expect(findings(slide(#"<div class="title-slide"><h2>T</h2></div>"#, .image("welle.png"))).isEmpty)
        #expect(findings(slide(#"<div class="section"><p>Teil 1</p><h2>S</h2></div>"#, .image("welle.png"))).isEmpty)
    }

    @Test func alsoOnOrdinarySlides() {
        // Since ADR 0015: image on every Folienart, contrast via the veil.
        #expect(findings(slide("<h2>Normale Folie</h2><p>Text</p>", .image("welle.png"))).isEmpty)
    }

    @Test func inHTMLIsEsAFinding() {
        let found = findings(slide(image + #"<div class="section"><h2>S</h2></div>"#, nil))
        #expect(found.count == 1)
        #expect(found.first?.message.contains("Reiter „Hintergrund“") == true)
        #expect(found.first?.message.contains("background_set") == true)
    }

    @Test func textVersionAllowsEsOut() {
        let slide = Slide(id: "a", html: #"<div class="title-slide"><h2>Start</h2></div>"#, background: .image("welle.png"))
        #expect(!TextVersion.html(for: Deck(language: "de", slides: [slide]), withNotes: false).contains("welle"))
    }

    @Test func baseStylePutsTheImageBorderlessBehindTheContent() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains("section[aria-roledescription] > img.background {"))
        #expect(style.contains("object-fit: cover"))
        #expect(style.contains("section[aria-roledescription]:has(> img.background) { position: relative; }"))
        #expect(style.contains("section[aria-roledescription] > img.background.contain { object-fit: contain; }"))
    }
}

@Suite("Text on background image")
struct TextOnBackgroundImageTests {
    private func css(_ values: [String: String] = [:], colors: [String: String] = [:]) -> String {
        Design.css(for: Theme(name: "T", values: colors, design: values))
    }

    @Test func veilWithComputedOpacity() {
        // Dimmed is the default (ADR 0029): veil in the area of the Vorlage, only without data-image-plain.
        let theme = Theme(name: "T")
        let opacity = Design.veilOpacity(for: theme, area: "accent")
        let style = Design.css(for: theme)
        #expect(style.contains("section[aria-roledescription]:has(> img.background) > .section { background: transparent; }"))
        #expect(style.contains("section[aria-roledescription]:has(> img.background):not([data-image-plain]) > .section::before { content: \"\"; position: absolute; inset: 0; background: var(--color-accent); opacity: \(opacity);"))
        #expect(style.contains("section[aria-roledescription]:has(> img.background) > .section > * { position: relative; }"))
    }

    /// Blends the area color with opacity over white or black – like the browser in sRGB.
    private func mix(_ area: Color, _ opacity: Double, over image: Int) -> Color {
        func k(_ f: Int) -> Int { Int((opacity * Double(f) + (1 - opacity) * Double(image)).rounded()) }
        return Color(red: k(area.red), green: k(area.green), blue: k(area.blue))
    }

    @Test(arguments: ["accent", "background", "surface"])
    func veilHoldsTheContrastInWorstCase(_ area: String) {
        let theme = Theme.standard
        let opacity = Design.veilOpacity(for: theme, area: area)
        #expect(Double(opacity)! > 0 && Double(opacity)! <= 1)
        let f = Design.Area(area)
        let reason = Color(css: theme.value(f.background))!
        for image in [0, 255] {
            let bottom = mix(reason, Double(opacity)!, over: image)
            #expect(Color(css: theme.value(f.text))!.contrast(to: bottom) >= 4.5, "\(area) Text über \(image)")
            #expect(Color(css: theme.value(f.secondaryText))!.contrast(to: bottom) >= 4.5, "\(area) Nebentext über \(image)")
            #expect(Color(css: theme.value(f.heading))!.contrast(to: bottom) >= 3, "\(area) Überschrift über \(image)")
        }
    }

    @Test func veilNotStrongerAsNecessary() {
        // White on the default accent reaches 4.5 : 1 well before full opacity.
        #expect(Double(Design.veilOpacity(for: .standard, area: "accent"))! < 0.9)
    }

    @Test func eyebrowInAccentOnVeilIsChecked() {
        let theme = Theme(name: "T", design: ["section-background": "background", "section-kicker-color": "accent"])
        let opacity = Double(Design.veilOpacity(for: theme, area: "background"))!
        let reason = Color(css: theme.value("color-background"))!
        for image in [0, 255] {
            #expect(Color(css: theme.value("color-accent"))!.contrast(to: mix(reason, opacity, over: image)) >= 4.5)
        }
    }

    @Test func stillOnlyTokens() {
        for values in [["title-image-soften": "off"], ["section-image-soften": "on"], [:]] {
            let style = css(values)
            #expect(TokenColorsRule.colorLiterals(inCSS: style).isEmpty)
            #expect(!style.contains("transform"))
        }
    }

    @Test func sampleSlideWithSampleImage() {
        for range in ["Titelfolie", "Section"] {
            let slide = DesignSchema.sampleSlide(for: range, withBackgroundImage: true)
            #expect(slide.background?.kind == .image, "\(range)")
            #expect(!slide.html.contains("background"), "\(range)")
            let deck = Deck(language: "de", slides: [slide])
            #expect(SlidesScaffold.document(for: slide, in: deck).contains(#"<img class="background" src="data:image/svg+xml"#), "\(range)")
            #expect(Rules.standard.check(slide).isEmpty, "\(range)")
            #expect(Rules.standard.check(deck).isEmpty, "\(range)")
            #expect(ReferenceCheck.check(deck).isEmpty, "\(range)")
        }
    }

    @Test func agentKnowsTheBackground() {
        #expect(AgentContext.systemPrompt.contains("background_set"))
        #expect(!AgentContext.systemPrompt.contains(#"class="background""#))
    }
}

@Suite("Set background image")
struct BackgroundSetTests {
    private func deck(_ html: String) -> Deck {
        var d = Deck(language: "de", slides: [Slide(id: "s", html: html)])
        d.addMediumAdd(fileName: "welle.png", data: Data([1]))
        d.addMediumAdd(fileName: "berg.jpg", data: Data([2]))
        return d
    }

    @Test func setAllowsTheHTMLUntouched() {
        var d = deck("<h2>S</h2>")
        d.setSlideType(.section, for: "s")
        d.setBackground(.image("welle.png"), for: "s")
        #expect(d.slides[0].html == "<h2>S</h2>")
        #expect(d.slides[0].backgroundMedium == "welle.png")
        #expect(Rules.standard.check(d).isEmpty)
    }

    @Test func replaceAndRemove() {
        var d = deck(#"<div class="section"><h2>S</h2></div>"#)
        d.setBackground(.image("welle.png"), for: "s")
        d.setBackground(.image("berg.jpg", display: .fit), for: "s")
        #expect(d.slides[0].background == .image("berg.jpg", display: .fit))
        d.setBackground(nil, for: "s")
        #expect(d.slides[0].background == nil)
        #expect(d.slides[0].backgroundMedium == nil)
    }

    @Test func scaffoldSetsTheImageFullyByFront() {
        var d = deck(#"<div class="title-slide"><h2>T</h2></div>"#)
        d.setBackground(.image("welle.png"), for: "s")
        let html = SlidesScaffold.document(for: d.slides[0], in: d)
        #expect(html.contains("<img class=\"background\" src=\"medien/welle.png\" alt=\"\">\n<div class=\"title-slide\">"))
        d.setBackground(.image("welle.png", display: .fit), for: "s")
        #expect(SlidesScaffold.document(for: d.slides[0], in: d).contains(#"<img class="background contain" src="medien/welle.png" alt="">"#))
    }

    @Test func countsAsUsageAndReference() {
        var d = deck(#"<div class="title-slide"><h2>T</h2></div>"#)
        d.setBackground(.image("welle.png"), for: "s")
        #expect(d.usages(ofMedium: "welle.png") == ["s"])
        d.deleteMedium("welle.png")
        #expect(ReferenceCheck.check(d).map(\.reference) == ["medien/welle.png"])
    }
}
