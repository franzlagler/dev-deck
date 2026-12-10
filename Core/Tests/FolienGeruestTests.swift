import CoreGraphics
import Testing
@testable import DevDeckCore

@Suite("Folien-Gerüst")
struct FolienGeruestTests {
    let deck = Deck(sprache: "de", slides: [
        Slide(id: "a", html: "<h2>Erste</h2>"),
        Slide(id: "b", html: "<h2>Zweite</h2>"),
    ])

    @Test func setztDieSpracheDesDecks() {
        let html = FolienGeruest.dokument(fuer: deck.slides[1], in: deck)
        #expect(html.contains(#"<html lang="de">"#))
    }

    @Test func kennzeichnetSlideFuerScreenreader() {
        let html = FolienGeruest.dokument(fuer: deck.slides[1], in: deck)
        #expect(html.contains(#"aria-roledescription="Folie""#))
        #expect(html.contains(#"aria-label="Folie 2 von 2: Zweite""#))
    }

    @Test func enthaeltDasFragment() {
        let html = FolienGeruest.dokument(fuer: deck.slides[0], in: deck)
        #expect(html.contains("<h2>Erste</h2>"))
    }

    /// Regression: Skalierung per CSS-`transform` verschob die Folie aus dem sichtbaren Bereich
    /// (schwarze Vorschau). Skaliert wird ausschließlich über den Zoom der Darstellung.
    @Test func gerustSkaliertNichtSelbst() {
        let html = FolienGeruest.dokument(fuer: deck.slides[0], in: deck)
        #expect(!html.contains("transform"))
        #expect(html.contains("width: 1920px; height: 1080px"))
    }

    @Test func zoomPasstFolieInDieVerfuegbareFlaeche() {
        #expect(FolienGeruest.zoom(fuer: CGSize(width: 960, height: 540)) == 0.5)
        // Zu breite Fläche: Höhe begrenzt.
        #expect(FolienGeruest.zoom(fuer: CGSize(width: 3000, height: 540)) == 0.5)
        // Zu hohe Fläche: Breite begrenzt.
        #expect(FolienGeruest.zoom(fuer: CGSize(width: 480, height: 2000)) == 0.25)
    }

    @Test func zoomBeiLeererFlaecheIstPositiv() {
        #expect(FolienGeruest.zoom(fuer: .zero) > 0)
    }

    @Test func maskiertFolientitelImAttribut() {
        let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: #"<h2>"A" &amp; B</h2>"#)])
        let html = FolienGeruest.dokument(fuer: deck.slides[0], in: deck)
        #expect(html.contains(#"aria-label="Folie 1 von 1: &quot;A&quot; &amp; B""#))
    }
}

@Suite("Folien-Gerüst mit Theme")
struct FolienGeruestThemeTests {
    @Test func enthaeltThemeVariablenUndNutztSie() {
        let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")],
                        theme: Theme(name: "T", werte: ["color-background": "#101820"]))
        let html = FolienGeruest.dokument(fuer: deck.slides[0], in: deck)
        #expect(html.contains("--color-background: #101820;"))
        #expect(html.contains("background: var(--color-background)"))
        #expect(html.contains("color: var(--color-heading)"))
        #expect(html.contains("font-size: var(--size-md)"))
        #expect(html.contains("padding: var(--space-slide)"))
        #expect(html.contains("var(--space-block)"))
        #expect(html.contains("var(--space-gap)"))
        #expect(html.contains("border-radius: var(--radius)"))
        #expect(html.contains("border-radius: var(--radius-small)"))
        #expect(!html.contains("#fff;"))   // keine festen Farben mehr im Gerüst
    }
}

@Suite("Agent-Werkzeug theme_lesen")
struct ThemeLesenTests {
    @Test func liefertTokensUndKontraste() {
        var deck = Deck(sprache: "de", slides: [], theme: Theme(name: "Firma", werte: ["color-text": "#999999"]))
        var w = AgentWerkzeuge()
        let e = w.fuehreAus(name: "theme_lesen", eingabe: [:], deck: &deck)
        #expect(!e.istFehler)
        #expect(e.inhalt["name"]?.text == "Firma")
        let text = e.inhalt["tokens"]?.liste?.first { $0["name"]?.text == "--color-text" }
        #expect(text?["wert"]?.text == "#999999")
        // Tokens sind intern (ADR 0019): keine Verwendung als var(--…) mehr.
        #expect(text?["verwendung"] == nil)
        let paar = e.inhalt["kontrastpaare"]?.liste?.first { $0["vordergrund"]?.text == "--color-text" }
        #expect(paar?["erfuellt"]?.bool == false)
    }

    @Test func istDefiniertUndImPromptErwaehnt() {
        #expect(AgentWerkzeuge.definitionen.contains { $0["name"]?.text == "theme_lesen" })
        #expect(AgentKontext.systemPrompt.contains("theme_lesen"))
        #expect(!AgentKontext.systemPrompt.contains("var(--color-"))
    }
}
