import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import DevDeckCore

/// Dim image, title in a box, text checked on the unchanged image (ADR 0029).
@Suite("Image and text")
struct ImageAndTextTests {
    /// PNG 160 × 90: `links` on the left, `rechts` on the right (gray values 0…1).
    static func image(links: CGFloat, right: CGFloat) -> Data {
        let ctx = CGContext(data: nil, width: 160, height: 90, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(gray: links, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 80, height: 90))
        ctx.setFillColor(CGColor(gray: right, alpha: 1)); ctx.fill(CGRect(x: 80, y: 0, width: 80, height: 90))
        let data = NSMutableData()
        let target = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(target, ctx.makeImage()!, nil)
        CGImageDestinationFinalize(target)
        return data as Data
    }

    /// PNG 160 × 90: on the left `dunkel` (share 0…1 of the width) almost black, the rest almost white – an image with two zones.
    static func twoZones(dark: CGFloat) -> Data {
        let ctx = CGContext(data: nil, width: 160, height: 90, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(gray: 0.97, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 160, height: 90))
        ctx.setFillColor(CGColor(gray: 0.05, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 160 * dark, height: 90))
        let data = NSMutableData()
        let target = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(target, ctx.makeImage()!, nil)
        CGImageDestinationFinalize(target)
        return data as Data
    }

    /// PNG 640 × 360: white with fine black lines (2 px wide, every 8 px) – like text or a fine pattern.
    static func finePattern() -> Data {
        let ctx = CGContext(data: nil, width: 640, height: 360, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 640, height: 360))
        ctx.setFillColor(CGColor(gray: 0, alpha: 1))
        for x in stride(from: 0, to: 640, by: 8) { ctx.fill(CGRect(x: x, y: 0, width: 2, height: 360)) }
        let data = NSMutableData()
        let target = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(target, ctx.makeImage()!, nil)
        CGImageDestinationFinalize(target)
        return data as Data
    }

    private func titleSlide(_ html: String = "<hgroup><h2>Titel</h2><p>Untertitel</p></hgroup>") -> Slide {
        Slide(id: "t", html: html, background: .image("foto.png"), slideType: .titleSlide)
    }

    private func deck(_ slide: Slide, image: Data, theme: Theme = ThemeLibrary.light) -> Deck {
        Deck(language: "de", slides: [slide], media: ["foto.png": image], theme: theme)
    }

    private func findings(_ d: Deck) -> [Finding] { Rules.standard.check(d).filter { $0.rule == .textOnImage } }

    // MARK: Options

    @Test func optionsJeRange() throws {
        for p in ["title", "section", "statement", "content", "split", "agenda"] {
            let fade = try #require(DesignSchema.option("\(p)-image-soften"), "\(p)")
            #expect(fade.defaultValue == "on" && fade.selection.map(\.value) == ["on", "off"])
            #expect(fade.isImageSetting)
            let color = try #require(DesignSchema.option("\(p)-image-color"), "\(p)")
            #expect(color.defaultValue == "auto" && color.selection.map(\.value) == ["auto", "light", "dark"])
        }
        #expect(!DesignSchema.options.contains { $0.name.hasSuffix("-image-text") })
    }

    @Test func oldOptionRemoved() throws {
        let json = #"{"name":"T","werte":{},"gestaltung":{"title-image-text":"box"}}"#
        let t = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(t.designValues["title-image-text"] == nil)
        #expect(t.imageFaded(for: titleSlide()))
    }

    @Test func slideOverwritesAndIsStored() throws {
        var s = titleSlide()
        #expect(ThemeLibrary.light.imageFaded(for: s))
        s.imageFade = false
        s.imageTextColor = .light
        #expect(!ThemeLibrary.light.imageFaded(for: s))
        let read = try Deck(package: deck(s, image: Self.image(links: 0, right: 0)).package()).slides[0]
        #expect(read.imageFade == false && read.imageTextColor == .light)
        var t = ThemeLibrary.light
        t.designValues["title-image-soften"] = "off"
        #expect(!t.imageFaded(for: titleSlide()))
    }

    // MARK: Stylesheet

    @Test func veilOnlyWhenFaded() {
        let css = Design.css(for: ThemeLibrary.light)
        #expect(css.contains("section[aria-roledescription]:has(> img.background):not([data-image-plain]) > .title-slide::before"))
        #expect(css.contains("section[aria-roledescription]:has(> img.background):not([data-image-plain]):not(:has(> .title-slide, > .section, > .statement))::after"))
        // The box of the Vorlage no longer exists – it is a class.
        #expect(!css.contains("max-width: 75%; }"))
        #expect(SlidesScaffold.slidesStyle.contains(":is(.title-slide, .section, .statement) > .box { flex: none; width: fit-content; max-width: 75%; margin: 0; }"))
        var s = titleSlide(); s.imageFade = false
        #expect(SlidesScaffold.document(for: s, in: deck(s, image: Self.image(links: 0, right: 0))).contains(" data-image-plain>"))
        #expect(!SlidesScaffold.document(for: titleSlide(), in: deck(titleSlide(), image: Self.image(links: 0, right: 0))).contains(" data-image-plain>"))
    }

    // MARK: Check image and text color

    @Test func automaticTextColor() {
        var s = titleSlide(); s.imageFade = false
        let dark = deck(s, image: Self.image(links: 0.05, right: 0.05))
        #expect(dark.textColorOnImage(for: s) == ThemeLibrary.light.value("color-background"))
        let light = deck(s, image: Self.image(links: 0.97, right: 0.97))
        #expect(light.textColorOnImage(for: s) == ThemeLibrary.light.value("color-text"))
        // Dimmed has no text color of its own.
        #expect(deck(titleSlide(), image: Self.image(links: 0.05, right: 0.05)).textColorOnImage(for: titleSlide()) == nil)
        // The color applies to the slide's text; boxes keep theirs.
        let html = SlidesScaffold.document(for: s, in: dark)
        #expect(html.contains("--color-heading: \(ThemeLibrary.light.value("color-background"));"))
    }

    /// For mixed images, what counts is on how much of the area a color is readable – not the single worst
    /// point, which is close to 1 : 1 for both colors and would leave the choice to chance.
    @Test func automaticallyChoosesTheColorForTheLargestPart() {
        var s = Slide(id: "i", html: "<h2>Titel</h2>", background: .image("foto.png")); s.imageFade = false
        let light = ThemeLibrary.light.value("color-background"), dark = ThemeLibrary.light.value("color-text")
        // Three quarters dark: light text.
        #expect(deck(s, image: Self.twoZones(dark: 0.75)).textColorOnImage(for: s) == light)
        // Three quarters light: dark text.
        #expect(deck(s, image: Self.twoZones(dark: 0.25)).textColorOnImage(for: s) == dark)
    }

    /// Every unchanged image gets a general notice – never with a value.
    @Test func findingAsksForOwnCheck() {
        var s = titleSlide(); s.imageFade = false
        // Calm dark image, light text: enough contrast – still a notice, without a number.
        let calm = findings(deck(s, image: Self.image(links: 0.05, right: 0.05)))
        #expect(calm.count == 1 && calm.first?.step == .toCheck)
        #expect(calm.first?.message.contains("themselves") == true)
        #expect(calm.first?.message.contains("Bild abschwächen") == true)
        #expect(calm.first?.message.contains(" : 1") == false)
        // Mixed image: the same notice, here too without a value.
        let mixed = findings(deck(s, image: Self.image(links: 0.0, right: 1.0))).first?.message ?? ""
        #expect(!mixed.contains(" : 1"))
        #expect(mixed.contains("themselves") && mixed.contains("Bild abschwächen"))
    }

    @Test func weakenedImageNeedsNoHint() {
        #expect(findings(deck(titleSlide(), image: Self.image(links: 0.0, right: 1.0))).isEmpty)
    }

    @Test func rule13ChecksTextOnUnchangedImage() {
        var s = titleSlide(); s.imageFade = false
        // Calm dark image: Automatic picks light – enough contrast, only the general notice.
        #expect(findings(deck(s, image: Self.image(links: 0.05, right: 0.05))).allSatisfy { !$0.message.contains(" : 1") })
        // Forced dark on dark: the same notice, without a value.
        s.imageTextColor = .dark
        let found = findings(deck(s, image: Self.image(links: 0.05, right: 0.05)))
        #expect(found.count == 1)
        #expect(found.first?.message.contains(" : 1") == false)
        #expect(found.first?.message.contains("Bild abschwächen") == true)
        // Half black, half white under the title (bottom left to the middle): no color suffices.
        s.imageTextColor = nil
        #expect(findings(deck(s, image: Self.image(links: 0.0, right: 1.0))).count == 1)
    }

    @Test func fineDetailsAreNotAveragedAway() {
        // Text over a fine pattern is hard to read, even if the image looks light gray on average.
        var s = titleSlide(); s.imageFade = false
        #expect(findings(deck(s, image: Self.finePattern())).count == 1)
    }

    /// PNG 90 × 160 (portrait): top third black, the rest white.
    static func portrait() -> Data {
        let ctx = CGContext(data: nil, width: 90, height: 160, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 90, height: 160))
        ctx.setFillColor(CGColor(gray: 0, alpha: 1)); ctx.fill(CGRect(x: 0, y: 110, width: 90, height: 50))
        let data = NSMutableData()
        let target = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(target, ctx.makeImage()!, nil)
        CGImageDestinationFinalize(target)
        return data as Data
    }

    @Test func checkedIsTheVisibleViewport() {
        // „Füllen“ shows only the middle of a portrait image; the black top third is not visible.
        // On the visible white, dark text suffices – only the general notice.
        let s = Slide(id: "i", html: "<h2>Titel</h2><p>Text</p>", background: .image("foto.png"), imageFade: false)
        #expect(findings(deck(s, image: Self.portrait())).allSatisfy { !$0.message.contains(" : 1") })
        // When fitted, the whole image is visible – then the black counts too.
        let fitted = Slide(id: "i", html: "<h2>Titel</h2><p>Text</p>", background: .image("foto.png", display: .fit), imageFade: false)
        let fully = findings(deck(fitted, image: Self.portrait()))
        #expect(fully.count == 1 && fully.first?.message.contains(" : 1") == false)
    }

    @Test func fadedOrInBoxWithoutFinding() {
        let restless = Self.image(links: 0.0, right: 1.0)
        #expect(findings(deck(titleSlide(), image: restless)).isEmpty)
        var inBox = titleSlide().withTitleInBox(true)
        inBox.imageFade = false
        #expect(findings(deck(inBox, image: restless)).isEmpty)
    }

    @Test func themeImageIsChecked() {
        var t = ThemeLibrary.light
        t.designValues["title-background"] = "image"
        t.designValues["title-image-soften"] = "off"
        t.designValues["title-image-color"] = "dark"
        t.images["title-background"] = Self.image(links: 0.05, right: 0.05)
        let s = Slide(id: "t", html: "<hgroup><h2>Titel</h2><p>U</p></hgroup>", slideType: .titleSlide)
        #expect(findings(Deck(language: "de", slides: [s], theme: t)).count == 1)
    }

    // MARK: Title in a box

    @Test func titleInBoxAsClassName() {
        let t = titleSlide()
        #expect(!t.titleInBox)
        let an = t.withTitleInBox(true)
        #expect(an.html == #"<hgroup class="box"><h2>Titel</h2><p>Untertitel</p></hgroup>"#)
        #expect(an.titleInBox)
        #expect(an.withTitleInBox(false).html == t.html)
        // Section without hgroup: Dachzeile and title go into one box together.
        let section = Slide(id: "s", html: "<p>Teil 2</p>\n<h2>Fehler</h2>", slideType: .section)
        let sectionAn = section.withTitleInBox(true)
        #expect(sectionAn.html == "<div class=\"box\">\n<p>Teil 2</p>\n<h2>Fehler</h2>\n</div>")
        #expect(sectionAn.titleInBox)
        #expect(sectionAn.withTitleInBox(false).html == section.html)
        #expect(Design.css(for: ThemeLibrary.light).contains(".section > .box > p:first-child"))
    }
}
