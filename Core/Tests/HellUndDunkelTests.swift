import Foundation
import Testing
@testable import DevDeckCore

/// Light and Dark: the pair of fixed Themes in the style of a code editor (ADR 0025).
@Suite("Light and Dark")
struct HellUndDunkelTests {
    @Test func ersetzenStandardUndEditor() {
        let bibliothek = ThemeBibliothek()
        #expect(Array(bibliothek.alle.map(\.name).prefix(2)) == ["Hell", "Dunkel"])
        #expect(Array(bibliothek.alle.map(\.kennung).prefix(2)) == [ThemeBibliothek.standardKennung, "editor"])
        #expect(ThemeBibliothek.hell.version == 1 && ThemeBibliothek.dunkel.version == 1)
    }

    @Test func einPaarMitGleicherGestaltung() {
        let hell = ThemeBibliothek.hell, dunkel = ThemeBibliothek.dunkel
        // Equal except for the color of the agenda numbers (the accent blue is not enough for text on anthracite, 3.5 : 1), the title size and the shape of the guide lines.
        let verschieden: Set<String> = ["agenda-number-color", "title-size", "chart-grid"]
        #expect(hell.gestaltungswerte.filter { !verschieden.contains($0.key) } == dunkel.gestaltungswerte.filter { !verschieden.contains($0.key) })
        #expect(hell.gestaltung("agenda-number-color") == "accent" && dunkel.gestaltung("agenda-number-color") == "heading")
        #expect(hell.gestaltung("title-align") == "start" && hell.gestaltung("title-valign") == "bottom")
        #expect(hell.gestaltung("agenda-numbers") == "decimal")
        #expect(hell.gestaltung("agenda-number-size") == "md" && hell.gestaltung("section-kicker-font") == "text")
        #expect(hell.gestaltung("section-size") == "2xl" && hell.gestaltung("statement-size") == "2xl")
        #expect(hell.gestaltung("statement-align") == "center")
        for theme in [hell, dunkel] {
            #expect(theme.wert("callout-style") == "stripe", "\(theme.name)")
            // No border around boxes, callouts and code blocks: the area alone delimits. The lines of the structures stay 2 px.
            #expect(theme.wert("border-width") == "0px", "\(theme.name)")
            #expect(theme.wert("code-border-width") == "0px", "\(theme.name)")
            #expect(theme.wert("line-width") == "2px", "\(theme.name)")
            #expect(theme.wert("font-code").hasPrefix("\"JetBrains Mono\""), "\(theme.name)")
        }
    }

    @Test func farbenWieVereinbart() {
        let hell = ThemeBibliothek.hell, dunkel = ThemeBibliothek.dunkel
        #expect(hell.wert("color-background") == "#ffffff" && hell.wert("color-accent") == "#0064d2")
        #expect(dunkel.wert("color-background") == "#1f1f24")
        // System blue, a touch darker for white text; links lighter for the dark ground.
        #expect(dunkel.wert("color-accent") == "#0071e3" && dunkel.wert("color-on-accent") == "#ffffff")
        #expect(dunkel.wert("color-link") == "#5aa9ff")
        #expect(!hell.istDunkel && dunkel.istDunkel)
        #expect(hell.wert("color-box-border") == "#c7c7cc" && dunkel.wert("color-box-border") == "#5a5a60")
    }

    @Test func werteStehenImThemeNichtImSchema() {
        // Every color value is in the Theme: if a default value of the scheme changes, Light and Dark stay the same.
        for theme in [ThemeBibliothek.hell, ThemeBibliothek.dunkel] {
            for token in TokenSchema.tokens where token.art == .farbe && token.erbtVon == nil {
                #expect(theme.werte[token.name] != nil, "\(theme.name): \(token.name)")
            }
        }
        // The scheme itself remains unchanged.
        #expect(Theme.standard.wert("color-accent") == TokenSchema.token("color-accent")?.standardwert)
    }

    @Test func namenUebersetzt() {
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(ThemeBibliothek.hell.anzeigename == "Light")
            #expect(ThemeBibliothek.dunkel.anzeigename == "Dark")
            // Custom Themes are named as they were called.
            #expect(Theme(name: "Hell").anzeigename == "Hell")
        }
    }
}

/// Card of the Theme gallery: type samples in title, body and code fonts, below them the colors of the Theme as
/// overlapping circles – all with the real stylesheet. The name sits under the card, not on it.
@Suite("Gallery card")
struct GaleriefolieTests {
    @Test func schriftprobeInDerTitelschrift() {
        #expect(Theme.galeriefolie.folientitel == "Aa Bb Cc")
        #expect(Theme.galeriefolie.html.contains("<h2>Aa Bb Cc</h2>"))
    }

    @Test func schriftprobeInFliesstextUndCodeSchrift() {
        let html = Theme.galeriefolie.html
        #expect(html.contains("<span>Aa Bb Cc</span>"))
        #expect(html.contains("<code>{ } =&gt; 0x1F</code>"))
    }

    @Test func farbenAusDenTokensDesThemes() {
        let html = Theme.galeriefolie.html
        for token in ["color-accent", "color-text", "color-surface", "syntax-keyword", "syntax-string"] {
            #expect(html.contains("var(--\(token))"), "\(token)")
        }
        // The circles are decoration; the name under the card says which Theme it is.
        #expect(html.contains(#"aria-hidden="true""#))
    }

    @Test func kreiseMitKontur() {
        // 1 pt in the gallery: cards there are a good 200 pt wide, the slide 1920 px – so 8 px on the slide. In the
        // text color: dark on light Themes, light on dark ones.
        // Otherwise the area disappears when it has almost the color of the background.
        let html = Theme.galeriefolie.html
        #expect(html.contains("box-shadow: inset 0 0 0 8px var(--color-text)"))
    }

    @Test func bestehtDasRegelwerk() {
        #expect(Regelwerk.standard.pruefe(Theme.galeriefolie).isEmpty)
    }

    @Test func keinPlatzhalterbildAufDerKarte() {
        var theme = ThemeBibliothek.hell
        theme.gestaltungswerte["title-background"] = "image"
        let folie = Theme.galeriefolie
        let html = FolienGeruest.dokument(fuer: folie, in: Deck(sprache: "de", slides: [folie], theme: theme), platzhalter: true)
        #expect(html.contains("img.placeholder { display: none; }"))
    }

    @Test func zeigtDasBildDesThemes() {
        var theme = ThemeBibliothek.hell
        theme.gestaltungswerte["section-background"] = "image"
        theme.bilder["section-background"] = Data([0xff, 0xd8, 0xff])
        let folie = Slide(id: "g", html: "<p>Teil 1</p><h2>Grundlagen</h2>", folienart: .section)
        let html = FolienGeruest.dokument(fuer: folie, in: Deck(sprache: "de", slides: [folie], theme: theme), platzhalter: true)
        #expect(html.contains(#"src="theme-bilder/section-background.jpg""#))
    }
}
