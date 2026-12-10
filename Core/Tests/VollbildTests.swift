import Foundation
import Testing
@testable import DevDeckCore

/// Vollbild: an image across the whole slide, as content with a text alternative (ADR 0027).
@Suite("Vollbild")
struct VollbildTests {
    private func deck(sprache: String = "de") -> Deck {
        var d = Deck(sprache: sprache, slides: [], medien: ["moodboard.png": Data([0x89, 0x50, 0x4e, 0x47])])
        d.setzeTextalternative(Textalternative(text: "Farbflächen in Blau und Koralle", dekorativ: false), fuerMedium: "moodboard.png")
        return d
    }

    @Test func vorlageInDerGalerie() {
        #expect(Vorlage.allCases.suffix(2) == [.vollbild, .leer])
        #expect(Vorlage.vollbild.name == "Vollbild")
        #expect(Vorlage.vollbild.folienart == .vollbild)
        #expect(Vorlage.vollbild.brauchtBild)
        #expect(!Vorlage.leer.brauchtBild)
        Lokalisierung.$ueberschrieben.withValue("en") { #expect(Vorlage.vollbild.name == "Full screen") }
    }

    @Test func htmlMitUnsichtbaremTitelUndUnterschrift() {
        let html = Vorlage.vollbild(titel: "Moodboard", medium: "moodboard.png", unterschrift: "Abb. 1 – Farben", in: deck())
        #expect(html == """
        <h2 class="visually-hidden">Moodboard</h2>
        <figure>
          <img src="medien/moodboard.png" alt="Farbflächen in Blau und Koralle">
          <figcaption>Abb. 1 – Farben</figcaption>
        </figure>
        """)
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: html)).isEmpty)
    }

    @Test func ohneUnterschriftKeinFigcaption() {
        let html = Vorlage.vollbild(titel: "", medium: "moodboard.png", unterschrift: "  ", in: deck(sprache: "en"))
        #expect(!html.contains("figcaption"))
        // Without a title of its own a placeholder in the deck's language.
        #expect(html.hasPrefix(#"<h2 class="visually-hidden">Hidden title</h2>"#))
    }

    @Test func eigeneTexteWerdenMaskiert() {
        let html = Vorlage.vollbild(titel: "A <b> & C", medium: "moodboard.png", unterschrift: "x < y", in: deck())
        #expect(html.contains(">A &lt;b&gt; &amp; C</h2>"))
        #expect(html.contains("<figcaption>x &lt; y</figcaption>"))
    }

    @Test func neueSlideImDeck() throws {
        var d = deck()
        let id = d.neueVollbildSlide(nach: nil, titel: "Moodboard", medium: "moodboard.png", unterschrift: "")
        let slide = try #require(d.slides.first { $0.id == id })
        // The Folienart Vollbild carries the layout, there is no class in the HTML (ADR 0050).
        #expect(slide.html.contains("<figure>") && !slide.html.contains("fullscreen"))
        #expect(slide.folientitel == "Moodboard")
        #expect(slide.folienart == .vollbild)
    }

    @Test func galerieVorschauOhneMedium() {
        // The gallery shows the Vorlage with a mountain landscape in the Theme's colors – without a Befund (no colorful sample image).
        var theme = Theme.standard
        theme.werte["color-text-muted"] = "#000000"
        theme.werte["color-background"] = "#ffffff"
        let eigen = Vorlage.vollbild.html(in: Deck(sprache: "de", slides: [], theme: theme))
        #expect(eigen.contains("%23bfbfbf") && eigen.contains("%23808080"))
        #expect(!eigen.contains("f9d36b"))
        #expect(eigen.contains("Berglandschaft"))
        let html = Vorlage.vollbild.html(in: Deck(sprache: "de", slides: []))
        #expect(html.contains("<figure>") && !html.contains("fullscreen"))
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: html, folienart: .vollbild)).isEmpty)
    }

    @Test func stylesheetFuelltDieFolie() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains("section[aria-roledescription] > figure.fullscreen { position: absolute; inset: 0; margin: 0; }"))
        #expect(stil.contains("section[aria-roledescription] > figure.fullscreen > img { width: 100%; height: 100%; max-width: none; object-fit: cover; }"))
        // The caption sits in the box in checked colors, never directly on the image.
        #expect(stil.contains("section[aria-roledescription] > figure.fullscreen > figcaption { position: absolute; left: var(--space-slide); bottom: var(--space-slide); max-width: 60%; background: var(--color-background); color: var(--color-text);"))
    }

    @Test func textfassungHatBildUndUnterschrift() {
        let slide = Slide(id: "s", html: Vorlage.vollbild(titel: "Moodboard", medium: "moodboard.png", unterschrift: "Abb. 1", in: deck()))
        let text = Textfassung.html(fuer: Deck(sprache: "de", slides: [slide]), mitNotizen: false)
        #expect(text.contains("Farbflächen in Blau und Koralle"))
        #expect(text.contains("Abb. 1"))
    }

    @Test func keineKlasseMehrImKatalogUndBeimAgent() {
        #expect(!Klassen.katalog.contains { $0.name == "fullscreen" })
        #expect(!AgentKontext.systemPrompt.contains(#"class="fullscreen""#))
        #expect(AgentKontext.systemPrompt.contains("vollbild"))
    }

    @Test func dasGeruestMarkiertDieFigur() {
        let html = "<h2 class=\"visually-hidden\">T</h2>\n<figure>\n  <img src=\"medien/moodboard.png\" alt=\"x\">\n</figure>"
        let slide = Slide(id: "s", html: html, folienart: .vollbild)
        #expect(FolienGeruest.dokument(fuer: slide, in: Deck(sprache: "de", slides: [slide])).contains(#"<figure class="fullscreen">"#))
        // On a free slide the same figure remains an ordinary figure.
        let frei = Slide(id: "f", html: html)
        #expect(!FolienGeruest.dokument(fuer: frei, in: Deck(sprache: "de", slides: [frei])).contains(#"<figure class="fullscreen">"#))
    }

    @Test func aeltereVollbildFolienWerdenZurFolienart() {
        let alt = #"<h2 class="visually-hidden">T</h2><figure class="fullscreen"><img src="medien/a.png" alt="x"></figure>"#
        let (html, art) = Folienart.uebernimm(aus: alt)
        #expect(art == .vollbild)
        #expect(html == #"<h2 class="visually-hidden">T</h2><figure><img src="medien/a.png" alt="x"></figure>"#)
        #expect(Slide(id: "a", html: alt).wirksameFolienart == .vollbild)
        #expect(Folienart.uebernimm(aus: "<h2>T</h2><figure><img src=\"x\" alt=\"y\"></figure>").art == nil)
    }

    @Test func vollbildIstGerahmt() {
        #expect(Vorlage.vollbild.folienart == .vollbild)
        #expect(Vorlage.vollbild.gerahmt)
        #expect(Folienart.vollbild.klasse == nil)
        #expect(Folienart.vollbild.name == "Vollbild")
    }
}
