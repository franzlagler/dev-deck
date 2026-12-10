import Foundation
import Testing
@testable import DevDeckCore

/// Hell und Dunkel: das Paar der festen Themes im Stil eines Code-Editors (ADR 0025).
@Suite("Hell und Dunkel")
struct HellUndDunkelTests {
    @Test func ersetzenStandardUndEditor() {
        let bibliothek = ThemeBibliothek()
        #expect(Array(bibliothek.alle.map(\.name).prefix(2)) == ["Hell", "Dunkel"])
        #expect(Array(bibliothek.alle.map(\.kennung).prefix(2)) == [ThemeBibliothek.standardKennung, "editor"])
        #expect(ThemeBibliothek.hell.version == 1 && ThemeBibliothek.dunkel.version == 1)
    }

    @Test func einPaarMitGleicherGestaltung() {
        let hell = ThemeBibliothek.hell, dunkel = ThemeBibliothek.dunkel
        // Gleich bis auf die Farbe der Agenda-Zahlen (Das Akzentblau reicht auf Anthrazit nicht für Text, 3,5 : 1), die Titelgröße und die Form der Hilfslinien.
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
            // Kein Rahmen um Kästen, Callouts und Code-Blöcke: Die Fläche grenzt allein ab. Die Linien der Strukturen bleiben 2 px.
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
        // Systemblau, eine Spur dunkler für weiße Schrift; Links heller für den dunklen Grund.
        #expect(dunkel.wert("color-accent") == "#0071e3" && dunkel.wert("color-on-accent") == "#ffffff")
        #expect(dunkel.wert("color-link") == "#5aa9ff")
        #expect(!hell.istDunkel && dunkel.istDunkel)
        #expect(hell.wert("color-box-border") == "#c7c7cc" && dunkel.wert("color-box-border") == "#5a5a60")
    }

    @Test func werteStehenImThemeNichtImSchema() {
        // Jeder Farbwert steht im Theme: Ändert sich ein Standardwert des Schemas, bleiben Hell und Dunkel gleich.
        for theme in [ThemeBibliothek.hell, ThemeBibliothek.dunkel] {
            for token in TokenSchema.tokens where token.art == .farbe && token.erbtVon == nil {
                #expect(theme.werte[token.name] != nil, "\(theme.name): \(token.name)")
            }
        }
        // Das Schema selbst bleibt unverändert.
        #expect(Theme.standard.wert("color-accent") == TokenSchema.token("color-accent")?.standardwert)
    }

    @Test func namenUebersetzt() {
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(ThemeBibliothek.hell.anzeigename == "Light")
            #expect(ThemeBibliothek.dunkel.anzeigename == "Dark")
            // Eigene Themes heißen, wie man sie genannt hat.
            #expect(Theme(name: "Hell").anzeigename == "Hell")
        }
    }
}

/// Karte der Theme-Galerie: Schriftproben in Titel-, Fließtext- und Code-Schrift, darunter die Farben des Themes als
/// überlappende Kreise – alles mit dem echten Stylesheet. Der Name steht unter der Karte, nicht darauf.
@Suite("Galerie-Karte")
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
        // Die Kreise sind Schmuck; der Name unter der Karte sagt, welches Theme es ist.
        #expect(html.contains(#"aria-hidden="true""#))
    }

    @Test func kreiseMitKontur() {
        // 1 pt in der Galerie: Karten sind dort gut 200 pt breit, die Folie 1920 px – also 8 px auf der Folie. In der
        // Textfarbe: dunkel auf hellen Themes, hell auf dunklen.
        // Sonst verschwindet die Fläche, wenn sie fast die Farbe des Hintergrunds hat.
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
