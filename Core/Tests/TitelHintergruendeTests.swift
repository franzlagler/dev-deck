import Foundation
import Testing
@testable import DevDeckCore

/// Hintergründe der Titelfolie in Terminal, Studio und Weich; Section hat denselben (ADR 0053, 0073).
@Suite("Titelhintergründe der Themes")
struct TitelHintergruendeTests {
    private func titelfolie() -> Slide {
        Slide(id: "t", html: "<hgroup><h2>Accessible slides for developers</h2><p>Written in HTML and CSS</p></hgroup>", folienart: .titelfolie)
    }

    private func section() -> Slide {
        Slide(id: "s", html: "<hgroup><p>Part one</p><h2>Why accessibility matters</h2></hgroup>", folienart: .section)
    }

    // MARK: Terminal und Studio: Bild

    @Test(arguments: [ThemeBibliothek.terminal, ThemeBibliothek.studio])
    func bildFuerTitelfolieUndSection(theme: Theme) throws {
        for bereich in ["title", "section"] {
            #expect(theme.gestaltung("\(bereich)-background") == "image", "\(theme.name) \(bereich)")
            #expect(theme.gestaltung("\(bereich)-image-soften") == "off", "\(theme.name) \(bereich)")
            let daten = try #require(theme.bilder["\(bereich)-background"], "\(theme.name) \(bereich)")
            // JPEG, höchstens 2560 px breit (ADR 0028) und nicht groß.
            #expect(daten.prefix(2) == Data([0xFF, 0xD8]))
            #expect(daten.count < 400_000)
        }
        // Statement und Agenda bleiben bei der Farbe (ADR 0053).
        #expect(theme.gestaltung("statement-background") == "color")
        #expect(theme.bilder.keys.sorted() == ["section-background", "title-background"])
    }

    @Test(arguments: [ThemeBibliothek.terminal, ThemeBibliothek.studio])
    func textAufBildLesbar(theme: Theme) throws {
        for slide in [titelfolie(), section()] {
            let deck = Deck(sprache: "en", slides: [slide], theme: theme)
            let farbe = try #require(deck.textfarbeAufBild(fuer: slide), "\(theme.name) \(slide.id)")
            let kontrast = try #require(deck.kontrastAufBild(fuer: slide, farbe: farbe))
            #expect(kontrast >= 4.5, "\(theme.name) \(slide.id): \(kontrast)")
            // Ein unverändertes Bild bekommt immer den Hinweis „Prüfe selbst“ (ADR 0029); einen Verstoß gibt es nicht.
            let befunde = Regelwerk.standard.pruefe(deck).filter { $0.regel == .textAufBild }
            #expect(befunde.allSatisfy { $0.stufe == .zuPruefen }, "\(theme.name) \(slide.id)")
        }
    }

    @Test func terminalHelleSchriftStudioDunkle() throws {
        let t = Deck(sprache: "en", slides: [titelfolie()], theme: ThemeBibliothek.terminal)
        #expect(t.textfarbeAufBild(fuer: titelfolie()) == ThemeBibliothek.terminal.hellUndDunkel.hell)
        let s = Deck(sprache: "en", slides: [titelfolie()], theme: ThemeBibliothek.studio)
        #expect(s.textfarbeAufBild(fuer: titelfolie()) == ThemeBibliothek.studio.hellUndDunkel.dunkel)
    }

    // MARK: Weich: Verlauf

    @Test func weichKraeftigerVerlaufInThemeFarben() throws {
        let w = ThemeBibliothek.weich
        let verlauf = Hintergrund.verlauf("var(--color-accent)", "var(--color-info)", richtung: .diagonal)
        #expect(w.eigenerHintergrund("title-background") == verlauf)
        #expect(w.eigenerHintergrund("section-background") == verlauf)
        // Weiße Schrift: an jeder Stelle des Verlaufs mindestens 4,5 : 1.
        #expect(try #require(verlauf.schriftfarben(fuer: w)) == .aufAkzent)
        #expect(try #require(verlauf.kontrast(fuer: w)) >= 4.5)
        #expect(w.bilder.isEmpty)
    }

    @Test func uebrigeBereicheUnveraendert() {
        for theme in [ThemeBibliothek.terminal, ThemeBibliothek.studio, ThemeBibliothek.weich] {
            #expect(theme.eigenerHintergrund("statement-background") == .farbe("var(--color-background)"), "\(theme.name)")
            #expect(theme.version == 1, "\(theme.name)")
        }
    }
}
