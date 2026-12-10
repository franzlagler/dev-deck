import Foundation
import Testing
@testable import DevDeckCore

/// Background images in the Theme, per area; the slide takes precedence (ADR 0028).
@Suite("Images in the theme")
struct ThemeImagesTests {
    private let jpeg = Data([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10])

    private func themeWithImage() -> Theme {
        var t = Theme(name: "T", design: ["title-background": "image"])
        t.images["title-background"] = jpeg
        return t
    }

    private func titleSlide(_ background: Background? = nil) -> Slide {
        Slide(id: "t", html: "<hgroup><h2>Titel</h2><p>Untertitel</p></hgroup>", background: background, slideType: .titleSlide)
    }

    @Test func imagesStandNotInJSON() throws {
        let data = try JSONEncoder().encode(themeWithImage())
        #expect(!String(decoding: data, as: UTF8.self).contains("images"))
        #expect(try JSONDecoder().decode(Theme.self, from: data).images.isEmpty)
    }

    @Test func inDeckBundleNextToTheTheme() throws {
        let deck = Deck(language: "de", slides: [titleSlide()], theme: themeWithImage())
        let bundle = try deck.package()
        #expect(bundle.fileWrappers?["theme-images"]?.fileWrappers?["title-background.jpg"]?.regularFileContents == jpeg)
        #expect(try Deck(package: bundle).theme.images == ["title-background": jpeg])
        // Without images no folder.
        #expect(try Deck(language: "de", slides: []).package().fileWrappers?["theme-images"] == nil)
    }

    @Test func slideWithoutOwnBackgroundShowsTheThemeImage() {
        let deck = Deck(language: "de", slides: [titleSlide()], theme: themeWithImage())
        let image = #"<img class="background" src="theme-images/title-background.jpg" alt="">"#
        // In editing, presentation and export – not only with a placeholder.
        #expect(SlidesScaffold.document(for: deck.slides[0], in: deck).contains(image))
        #expect(SlidesScaffold.document(for: deck.slides[0], in: deck, placeholder: true).contains(image))
        #expect(!SlidesScaffold.document(for: deck.slides[0], in: deck, placeholder: true).contains("placeholder"))
        #expect(deck.theme.themeImage(for: deck.slides[0]) == "title-background")
    }

    @Test func ownBackgroundTheSlideHasPrecedence() {
        var deck = Deck(language: "de", slides: [titleSlide(.image("eigenes.jpg"))], theme: themeWithImage())
        deck.media["eigenes.jpg"] = jpeg
        let html = SlidesScaffold.document(for: deck.slides[0], in: deck)
        #expect(html.contains(#"src="media/eigenes.jpg""#))
        #expect(!html.contains("theme-images/"))
        let withColor = Slide(id: "f", html: "<h2>T</h2>", background: .color("#123456"), slideType: .titleSlide)
        #expect(!SlidesScaffold.document(for: withColor, in: Deck(language: "de", slides: [withColor], theme: themeWithImage())).contains("theme-images/"))
    }

    @Test func withoutImageLikeBefore() {
        let t = Theme(name: "T", design: ["title-background": "image"])
        let deck = Deck(language: "de", slides: [titleSlide()], theme: t)
        #expect(SlidesScaffold.document(for: deck.slides[0], in: deck, placeholder: true).contains("background placeholder"))
        #expect(!SlidesScaffold.document(for: deck.slides[0], in: deck).contains("img class=\"background"))
        // An image without the choice “Image” shows nothing.
        var withoutChoice = Theme(name: "T")
        withoutChoice.images["title-background"] = jpeg
        #expect(withoutChoice.themeImage(for: titleSlide()) == nil)
    }

    @Test func contentSlidesJeRange() {
        var t = Theme(name: "T", design: ["agenda-background": "image", "split-background-image": "image"])
        t.images["agenda-background"] = jpeg
        t.images["split-background-image"] = jpeg
        let agenda = Slide(id: "a", html: "<h2>Agenda</h2><ol><li>x</li></ol>", slideType: .agenda)
        let columns = Slide(id: "s", html: #"<h2>T</h2><div class="columns-2-1"><div>a</div><div>b</div></div>"#)
        let content = Slide(id: "i", html: "<h2>T</h2><p>x</p>")
        // The Agenda has no image in the Theme (only color and gradient).
        #expect(t.themeImage(for: agenda) == nil)
        // Free slides show no image of the Theme (ADR 0047).
        #expect(t.themeImage(for: columns) == nil)
        #expect(t.themeImage(for: content) == nil)
    }

    @Test func displayAndExportKnowTheImages() {
        let deck = Deck(language: "de", slides: [titleSlide()], theme: themeWithImage())
        #expect(deck.mediaForDisplay["theme-images/title-background.jpg"] == jpeg)
        let files = HTMLExport.files(for: deck)
        #expect(files["theme-images/title-background.jpg"] == jpeg)
        #expect(String(decoding: files["index.html"]!, as: UTF8.self).contains(#"src="theme-images/title-background.jpg""#))
    }

    @Test func duplicateTakesOverTheImages() throws {
        var b = ThemeLibrary()
        var t = b.new(name: "Own")
        t.images = ["title-background": jpeg]
        try b.save(t)
        #expect(try b.duplicate(t.identifier, name: "Copy").images == ["title-background": jpeg])
        #expect(b.theme(t.identifier)?.version == 2)
    }

    @Test func loadedImagesWithoutNewVersion() throws {
        // The library stores images next to themes.json; on loading they come back without triggering an update.
        var b = ThemeLibrary()
        let t = b.new(name: "Own")
        b.setLoadedImages(["section-background": jpeg], for: t.identifier)
        #expect(b.theme(t.identifier)?.images == ["section-background": jpeg])
        #expect(b.theme(t.identifier)?.version == 1)
    }
}
