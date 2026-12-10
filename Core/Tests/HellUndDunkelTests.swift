import Foundation
import Testing
@testable import DevDeckCore

/// Light and Dark: the pair of fixed Themes in the style of a code editor (ADR 0025).
@Suite("Light and Dark")
struct LightAndDarkTests {
    @Test func replaceStandardAndEditor() {
        let library = ThemeLibrary()
        #expect(Array(library.all.map(\.name).prefix(2)) == ["Light", "Dark"])
        #expect(Array(library.all.map(\.identifier).prefix(2)) == [ThemeLibrary.standardIdentifier, "editor"])
        #expect(ThemeLibrary.light.version == 1 && ThemeLibrary.dark.version == 1)
    }

    @Test func aPairWithSameDesign() {
        let light = ThemeLibrary.light, dark = ThemeLibrary.dark
        // Equal except for the color of the agenda numbers (the accent blue is not enough for text on anthracite, 3.5 : 1), the title size and the shape of the guide lines.
        let different: Set<String> = ["agenda-number-color", "title-size", "chart-grid"]
        #expect(light.designValues.filter { !different.contains($0.key) } == dark.designValues.filter { !different.contains($0.key) })
        #expect(light.design("agenda-number-color") == "accent" && dark.design("agenda-number-color") == "heading")
        #expect(light.design("title-align") == "start" && light.design("title-valign") == "bottom")
        #expect(light.design("agenda-numbers") == "decimal")
        #expect(light.design("agenda-number-size") == "md" && light.design("section-kicker-font") == "text")
        #expect(light.design("section-size") == "2xl" && light.design("statement-size") == "2xl")
        #expect(light.design("statement-align") == "center")
        for theme in [light, dark] {
            #expect(theme.value("callout-style") == "stripe", "\(theme.name)")
            // No border around boxes, callouts and code blocks: the area alone delimits. The lines of the structures stay 2 px.
            #expect(theme.value("border-width") == "0px", "\(theme.name)")
            #expect(theme.value("code-border-width") == "0px", "\(theme.name)")
            #expect(theme.value("line-width") == "2px", "\(theme.name)")
            #expect(theme.value("font-code").hasPrefix("\"JetBrains Mono\""), "\(theme.name)")
        }
    }

    @Test func colorsLikeAgreed() {
        let light = ThemeLibrary.light, dark = ThemeLibrary.dark
        #expect(light.value("color-background") == "#ffffff" && light.value("color-accent") == "#0064d2")
        #expect(dark.value("color-background") == "#1f1f24")
        // System blue, a touch darker for white text; links lighter for the dark ground.
        #expect(dark.value("color-accent") == "#0071e3" && dark.value("color-on-accent") == "#ffffff")
        #expect(dark.value("color-link") == "#5aa9ff")
        #expect(!light.isDark && dark.isDark)
        #expect(light.value("color-box-border") == "#c7c7cc" && dark.value("color-box-border") == "#5a5a60")
    }

    @Test func valuesStandInThemeNotInSchema() {
        // Every color value is in the Theme: if a default value of the scheme changes, Light and Dark stay the same.
        for theme in [ThemeLibrary.light, ThemeLibrary.dark] {
            for token in TokenSchema.tokens where token.kind == .color && token.inheritsOf == nil {
                #expect(theme.values[token.name] != nil, "\(theme.name): \(token.name)")
            }
        }
        // The scheme itself remains unchanged.
        #expect(Theme.standard.value("color-accent") == TokenSchema.token("color-accent")?.defaultValue)
    }

    @Test func namesTranslated() {
        Localization.$overwritten.withValue("en") {
            #expect(ThemeLibrary.light.displayName == "Light")
            #expect(ThemeLibrary.dark.displayName == "Dark")
            // Custom Themes are named as they were called.
            #expect(Theme(name: "Light").displayName == "Light")
        }
    }
}

/// Card of the Theme gallery: type samples in title, body and code fonts, below them the colors of the Theme as
/// overlapping circles – all with the real stylesheet. The name sits under the card, not on it.
@Suite("Gallery card")
struct GallerySlideTests {
    @Test func typeSampleInTheTitleFont() {
        #expect(Theme.gallerySlide.slideTitle == "Aa Bb Cc")
        #expect(Theme.gallerySlide.html.contains("<h2>Aa Bb Cc</h2>"))
    }

    @Test func typeSampleInBodyTextAndCodeFont() {
        let html = Theme.gallerySlide.html
        #expect(html.contains("<span>Aa Bb Cc</span>"))
        #expect(html.contains("<code>{ } =&gt; 0x1F</code>"))
    }

    @Test func colorsFromTheTokensOfTheThemes() {
        let html = Theme.gallerySlide.html
        for token in ["color-accent", "color-text", "color-surface", "syntax-keyword", "syntax-string"] {
            #expect(html.contains("var(--\(token))"), "\(token)")
        }
        // The circles are decoration; the name under the card says which Theme it is.
        #expect(html.contains(#"aria-hidden="true""#))
    }

    @Test func circlesWithOutline() {
        // 1 pt in the gallery: cards there are a good 200 pt wide, the slide 1920 px – so 8 px on the slide. In the
        // text color: dark on light Themes, light on dark ones.
        // Otherwise the area disappears when it has almost the color of the background.
        let html = Theme.gallerySlide.html
        #expect(html.contains("box-shadow: inset 0 0 0 8px var(--color-text)"))
    }

    @Test func consistsTheRules() {
        #expect(Rules.standard.check(Theme.gallerySlide).isEmpty)
    }

    @Test func noPlaceholderImageOnTheCard() {
        var theme = ThemeLibrary.light
        theme.designValues["title-background"] = "image"
        let slide = Theme.gallerySlide
        let html = SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide], theme: theme), placeholder: true)
        #expect(html.contains("img.placeholder { display: none; }"))
    }

    @Test func showsTheImageOfTheThemes() {
        var theme = ThemeLibrary.light
        theme.designValues["section-background"] = "image"
        theme.images["section-background"] = Data([0xff, 0xd8, 0xff])
        let slide = Slide(id: "g", html: "<p>Part 1</p><h2>Grundlagen</h2>", slideType: .section)
        let html = SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide], theme: theme), placeholder: true)
        #expect(html.contains(#"src="theme-images/section-background.jpg""#))
    }
}
