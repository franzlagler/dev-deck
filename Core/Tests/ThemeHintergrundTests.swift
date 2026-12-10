import Foundation
import Testing
@testable import DevDeckCore

@Suite("Hintergrund im Theme")
struct ThemeHintergrundTests {
    private func theme(_ wahl: String, _ hintergrund: Hintergrund? = nil, bereich: String = "title") -> Theme {
        var t = Theme(name: "T", gestaltung: ["\(bereich)-background": wahl])
        if let hintergrund { t.hintergruende["\(bereich)-background"] = hintergrund }
        return t
    }

    private func probleme(_ t: Theme) -> [Befund] {
        Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [], theme: t)).filter { $0.regel == .kontrast }
    }

    private let titel = Slide(id: "t", html: "<h2>T</h2>", folienart: .titelfolie)

    @Test func farbeVerlaufUndBild() {
        #expect(GestaltungsSchema.option("title-background")?.auswahl.map(\.wert) == ["color", "gradient", "image"])
        #expect(GestaltungsSchema.option("section-background")?.auswahl.map(\.wert) == ["color", "gradient", "image"])
        // Statement und Agenda haben nur Farbe und Verlauf.
        #expect(GestaltungsSchema.option("statement-background")?.auswahl.map(\.wert) == ["color", "gradient"])
        #expect(GestaltungsSchema.option("agenda-background")?.auswahl.map(\.wert) == ["color", "gradient"])
    }

    @Test func standardsSindThemeFarben() {
        #expect(Theme.standard.eigenerHintergrund("title-background") == .farbe("var(--color-background)"))
        #expect(Theme.standard.eigenerHintergrund("section-background") == .farbe("var(--color-accent)"))
        #expect(Theme.standard.eigenerHintergrund("statement-background") == .farbe("var(--color-background)"))
    }

    @Test func fruehereAuswahlGiltAlsThemeFarbe() {
        #expect(theme("accent").hintergrundWahl("title-background") == "color")
        #expect(theme("accent").eigenerHintergrund("title-background") == .farbe("var(--color-accent)"))
        #expect(theme("surface", bereich: "section").eigenerHintergrund("section-background") == .farbe("var(--color-surface)"))
        #expect(Gestaltung.css(fuer: theme("accent")).contains(".title-slide { background: var(--color-accent); color: var(--color-on-accent);"))
    }

    @Test func vorgabeFuerVerlaufAusThemeFarben() {
        #expect(theme("gradient").eigenerHintergrund("title-background") == .verlauf("var(--color-heading)", "var(--color-accent)"))
    }

    @Test func wirdGespeichertUndGelesen() throws {
        let t = theme("gradient", .verlauf("#0b2e59", "var(--color-accent)", richtung: .diagonal))
        let gelesen = try JSONDecoder().decode(Theme.self, from: JSONEncoder().encode(t))
        #expect(gelesen == t)
        #expect(gelesen.eigenerHintergrund("title-background") == .verlauf("#0b2e59", "var(--color-accent)", richtung: .diagonal))
    }

    @Test func verlaufMitSchriftAufAkzent() {
        let css = Gestaltung.css(fuer: theme("gradient", .verlauf("#0b2e59", "var(--color-accent)")))
        #expect(css.contains(".title-slide { background: linear-gradient(to bottom, #0b2e59, var(--color-accent)); color: var(--color-on-accent);"))
        #expect(css.contains(".title-slide h2 { color: var(--color-on-accent);"))
    }

    @Test func helleEigeneFarbeMitThemeSchrift() {
        let t = theme("color", .farbe("#fff8e1"), bereich: "section")
        #expect(Gestaltung.css(fuer: t).contains(".section { background: #fff8e1; color: var(--color-text);"))
        #expect(probleme(t).isEmpty)
    }

    @Test func zuWenigKontrastIstEinBefundDesThemes() {
        let t = theme("color", .farbe("#777777"), bereich: "statement")
        let gefunden = probleme(t)
        #expect(gefunden.count == 1)
        #expect(gefunden.first?.betrifftDeck == true)
        #expect(gefunden.first?.meldung.contains("Statement") == true)
        #expect(t.hintergrundProbleme.map(\.bereich) == ["Statement"])
    }

    @Test func akzentDachzeileMussReichen() {
        var t = theme("color", .farbe("#0b5cad"), bereich: "section")
        t.gestaltungswerte["section-kicker-color"] = "accent"
        #expect(probleme(t).contains { $0.meldung.contains("Dachzeile") })
    }

    @Test func schleierAufEigenemVerlauf() {
        var t = theme("gradient", .verlauf("#0b2e59", "#0b5cad"), bereich: "section")
        #expect(Gestaltung.css(fuer: t).contains("> .section::before { content: \"\"; position: absolute; inset: 0; background: linear-gradient(to bottom, #0b2e59, #0b5cad); opacity: "))
    }

    @Test func keineTokenPaareFuerEigeneHintergruende() {
        #expect(!theme("color", .farbe("#fff8e1")).kontrastpaare.contains { $0.grund == "Titelfolie: Hintergrund" })
        // Theme-Farben wie die Fläche behalten ihre festen Paare.
        #expect(theme("color", .farbe("var(--color-surface)")).kontrastpaare.contains { $0.grund == "Titelfolie: Hintergrund" })
    }

    // MARK: Bild

    @Test func bildImThemeOhneBildDerFolie() {
        let t = theme("image")
        let deck = Deck(sprache: "de", slides: [titel], theme: t)
        let bearbeiten = FolienGeruest.dokument(fuer: titel, in: deck, platzhalter: true)
        #expect(bearbeiten.contains(#"<img class="background placeholder" src="data:image/svg+xml"#))
        // Präsentation und Export: kein Platzhalter, die Vorlage steht auf der Hintergrundfarbe.
        #expect(!FolienGeruest.dokument(fuer: titel, in: deck).contains("placeholder"))
        #expect(Gestaltung.css(fuer: t).contains(".title-slide { background: var(--color-background); color: var(--color-text);"))
        #expect(Regelwerk.standard.pruefe(deck).isEmpty)
    }

    @Test func bildDerFolieErsetztDenPlatzhalter() {
        var slide = titel
        slide.hintergrund = .bild("welle.png")
        let deck = Deck(sprache: "de", slides: [slide], theme: theme("image"))
        let html = FolienGeruest.dokument(fuer: slide, in: deck, platzhalter: true)
        #expect(html.contains(#"<img class="background" src="medien/welle.png" alt="">"#))
        #expect(!html.contains("placeholder"))
    }

    @Test func platzhalterNurWoDasThemeEinBildVorsieht() {
        let normal = Slide(id: "s", html: "<h2>S</h2>")
        let deck = Deck(sprache: "de", slides: [normal, titel], theme: theme("image"))
        #expect(!FolienGeruest.dokument(fuer: normal, in: deck, platzhalter: true).contains("placeholder"))
        #expect(!FolienGeruest.dokument(fuer: titel, in: Deck(sprache: "de", slides: [titel]), platzhalter: true).contains("placeholder"))
    }

    @Test func themeSiehtEinBildVor() {
        #expect(theme("image").siehtBildVor(fuer: titel))
        #expect(!Theme.standard.siehtBildVor(fuer: titel))
    }

    // MARK: Name im Reiter

    @Test func folieNenntDenHintergrundDesThemes() {
        #expect(theme("gradient").hintergrundName(fuer: titel) == "Titelfolie: Verlauf")
        #expect(theme("image").hintergrundName(fuer: titel) == "Titelfolie: Bild")
        #expect(theme("color", .farbe("#fff8e1")).hintergrundName(fuer: titel) == "Titelfolie: Farbe #fff8e1")
        #expect(Theme.standard.hintergrundName(fuer: titel) == "Titelfolie: Farbe Hintergrund")
        #expect(Theme.standard.hintergrundName(fuer: Slide(id: "s", html: "<h2>S</h2>")) == "Farbe Hintergrund")
    }
}

@Suite("Farbvorschläge")
struct FarbvorschlaegeTests {
    @Test func themeFarbenAlsVerweis() {
        let vorschlaege = Hintergrund.vorschlaege(fuer: .standard)
        #expect(vorschlaege.map(\.name) == ["Hintergrund", "Fläche", "Akzent", "Überschrift", "Text"])
        #expect(vorschlaege[2].wert == "var(--color-accent)")
        #expect(vorschlaege[2].hex == Farbe(css: Theme.standard.wert("color-accent"))!.hex)
    }

    @Test func gleicheFarbenNurEinmal() {
        var t = Theme.standard
        t.werte["color-heading"] = "#1B1B1F"
        t.werte["color-text"] = "#1b1b1f"
        let vorschlaege = Hintergrund.vorschlaege(fuer: t)
        #expect(vorschlaege.count == 4)
        #expect(vorschlaege.last == .init(name: "Überschrift, Text", wert: "var(--color-heading)", hex: "#1b1b1f"))
    }

    @Test func nameEinesWerts() {
        #expect(Hintergrund.name(von: "var(--color-accent)", theme: .standard) == "Akzent")
        #expect(Hintergrund.name(von: "#123456", theme: .standard) == "#123456")
    }
}
