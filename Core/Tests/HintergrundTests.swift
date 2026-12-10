import Foundation
import Testing
@testable import DevDeckCore

@Suite("Hintergrund einer Folie")
struct HintergrundTests {
    private let titel = "<h2>Start</h2>"

    private func deck(_ hintergrund: Hintergrund?, html: String = "<h2>Folie</h2><p>Text</p>", theme: Theme = .standard) -> Deck {
        let art: Folienart = html == titel ? .titelfolie : .standard
        return Deck(sprache: "de", slides: [Slide(id: "s", html: html, hintergrund: hintergrund, folienart: art)], theme: theme)
    }

    private func befunde(_ deck: Deck) -> [Befund] {
        Regelwerk.standard.pruefe(deck).filter { $0.regel == .hintergrund }
    }

    // MARK: Speichern

    @Test func wirdImPackageGespeichert() throws {
        var d = deck(.verlauf("#0b2e59", "#0b5cad", richtung: .diagonal))
        d.slides.append(Slide(id: "t", html: titel, hintergrund: .bild("welle.png", darstellung: .einpassen), folienart: .titelfolie))
        let package = try d.package()
        #expect(package.fileWrappers?["slides"]?.fileWrappers?["s.hintergrund.json"] != nil)
        #expect(try Deck(package: package) == d)
    }

    @Test func ohneHintergrundKeineDatei() throws {
        let package = try deck(nil).package()
        #expect(package.fileWrappers?["slides"]?.fileWrappers?.keys.contains("s.hintergrund.json") == false)
    }

    @Test func altesHintergrundbildImHTMLWirdUebernommen() throws {
        let alt = "<img class=\"background\" src=\"medien/welle.png\" alt=\"\" role=\"presentation\">\n" + titel
        let package = try Deck(sprache: "de", slides: [Slide(id: "s", html: alt)]).package()
        let geladen = try Deck(package: package)
        #expect(geladen.slides[0].html == titel)
        #expect(geladen.slides[0].hintergrund == .bild("welle.png"))
    }

    // MARK: Farbe und Verlauf

    @Test func farbenWerdenVereinheitlicht() {
        #expect(Hintergrund.farbe("#ABC").farben == ["#aabbcc"])
        #expect(Hintergrund.farbe("rgb(255, 0, 0)").farben == ["#ff0000"])
    }

    @Test func cssDerArten() {
        #expect(Hintergrund.farbe("#112233").cssWert == "#112233")
        #expect(Hintergrund.verlauf("#000000", "#ffffff").cssWert == "linear-gradient(to bottom, #000000, #ffffff)")
        #expect(Hintergrund.verlauf("#000000", "#ffffff", richtung: .nachRechts).cssWert == "linear-gradient(to right, #000000, #ffffff)")
        #expect(Hintergrund.verlauf("#000000", "#ffffff", richtung: .diagonal).cssWert == "linear-gradient(to bottom right, #000000, #ffffff)")
        #expect(Hintergrund.verlauf("#000000", "#ffffff", richtung: .kreis).cssWert == "radial-gradient(circle, #000000, #ffffff)")
        #expect(Hintergrund.bild("welle.png").cssWert == nil)
    }

    @Test func helleFarbeBehaeltDieThemeSchrift() {
        let h = Hintergrund.farbe("#fff8e1")
        #expect(h.schriftfarben(fuer: .standard) == .theme)
        #expect(h.kontrast(fuer: .standard)! >= 4.5)
        #expect(befunde(deck(h)).isEmpty)
    }

    @Test func dunkleFarbeNimmtDieSchriftAufAkzent() {
        let h = Hintergrund.farbe("#101820")
        #expect(h.schriftfarben(fuer: .standard) == .aufAkzent)
        #expect(befunde(deck(h)).isEmpty)
    }

    @Test func mittleresGrauReichtFuerKeine() {
        let h = Hintergrund.farbe("#777777")
        #expect(h.schriftfarben(fuer: .standard) == nil)
        let gefunden = befunde(deck(h))
        #expect(gefunden.count == 1)
        #expect(gefunden.first?.slideID == "s")
        #expect(gefunden.first?.meldung.contains("Kontrast") == true)
    }

    @Test func verlaufWirdAnJederStelleGeprueft() {
        // Beide Enden für sich hätten genug Kontrast, nur nicht mit derselben Schrift.
        let h = Hintergrund.verlauf("#ffffff", "#000000")
        let proben = h.proben(fuer: .standard)
        #expect(proben.count > 20)
        #expect(proben.first == Farbe(rot: 255, gruen: 255, blau: 255))
        #expect(proben.last == Farbe(rot: 0, gruen: 0, blau: 0))
        #expect(h.schriftfarben(fuer: .standard) == nil)
        #expect(befunde(deck(h)).count == 1)
    }

    @Test func sanfterVerlaufIstInOrdnung() {
        #expect(Hintergrund.verlauf("#ffffff", "#e8eef7").schriftfarben(fuer: .standard) == .theme)
        #expect(Hintergrund.verlauf("#0b2e59", "#0b5cad").schriftfarben(fuer: .standard) == .aufAkzent)
    }

    @Test func ungueltigeFarbeIstEinBefund() {
        var h = Hintergrund.farbe("#ffffff")
        h.farben = ["blau"]
        #expect(befunde(deck(h)).count == 1)
    }

    @Test func themeWechselKannEinenBefundErzeugen() {
        var dunkel = Theme.standard
        dunkel.werte["color-text"] = "#ffffff"
        dunkel.werte["color-text-muted"] = "#dddddd"
        dunkel.werte["color-heading"] = "#ffffff"
        dunkel.werte["color-link"] = "#ffffff"
        dunkel.werte["color-on-accent"] = "#ffffff"
        let h = Hintergrund.farbe("#fff8e1")
        #expect(befunde(deck(h, theme: dunkel)).count == 1)
    }

    // MARK: Theme-Farben als Verweis

    @Test func themeFarbeBleibtEinVerweis() {
        let h = Hintergrund.farbe("var(--color-accent)")
        #expect(h.farben == ["var(--color-accent)"])
        #expect(h.hatGueltigeFarben)
        #expect(h.schriftfarben(fuer: .standard) == .aufAkzent)
    }

    @Test func verweisZiehtMitDemThemeMit() {
        var hell = Theme.standard
        hell.werte["color-accent"] = "#fff8e1"
        let h = Hintergrund.farbe("var(--color-accent)")
        #expect(h.proben(fuer: hell) == [Farbe(rot: 0xff, gruen: 0xf8, blau: 0xe1)])
        #expect(h.schriftfarben(fuer: hell) == .theme)
    }

    @Test func folienCSSLoestVerweiseAuf() {
        // Die Folie definiert Schrift-Tokens um; der Hintergrund muss deshalb als fester Wert stehen.
        let d = deck(.verlauf("var(--color-heading)", "var(--color-accent)"))
        #expect(Hintergrund.css(fuer: d).contains("background: linear-gradient(to bottom, \(Theme.standard.wert("color-heading")), \(Theme.standard.wert("color-accent")));"))
    }

    @Test func unbekannterTokenIstUngueltig() {
        #expect(!Hintergrund.farbe("var(--space-gap)").hatGueltigeFarben)
        #expect(!Hintergrund.farbe("var(--gibt-es-nicht)").hatGueltigeFarben)
        #expect(befunde(deck(.farbe("var(--space-gap)"))).count == 1)
    }

    // MARK: Gerüst

    @Test func geruestSetztDenHintergrundDerFolie() {
        let d = deck(.farbe("#fff8e1"))
        let html = FolienGeruest.dokument(fuer: d.slides[0], in: d)
        #expect(html.contains(#"<section aria-roledescription="Folie" aria-label="Folie 1 von 1: Folie" data-background="1">"#))
        #expect(html.contains(#"section[data-background="1"] { background: #fff8e1; }"#))
        #expect(!html.contains("<img class=\"background\""))
    }

    @Test func ohneHintergrundKeinAttribut() {
        let d = deck(nil)
        #expect(!FolienGeruest.dokument(fuer: d.slides[0], in: d).contains("data-background"))
    }

    @Test func schriftAufAkzentDefiniertDieTextfarbenUm() {
        let css = Hintergrund.css(fuer: deck(.farbe("#101820")))
        let auf = Theme.standard.wert("color-on-accent")
        #expect(css.contains(#"section[data-background="1"] { background: #101820; --color-text: \#(auf); --color-text-muted: \#(auf); --color-heading: \#(auf); --color-link: \#(auf); --color-border: \#(auf); }"#))
        // Flächen auf der Folie behalten ihre geprüften Theme-Farben.
        #expect(css.contains(#"section[data-background="1"] :is(.box, :is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid) > li, .hierarchy .node, .matrix td, pre, th, :not(pre) > code, :is(.callout-info, .callout-success, .callout-warning, .callout-error)) { --color-text: \#(Theme.standard.wert("color-text"));"#))
    }

    @Test func vorlagenWerdenDurchsichtig() {
        let css = Hintergrund.css(fuer: deck(.farbe("#fff8e1"), html: titel))
        #expect(css.contains(#"section[data-background="1"] > :is(.title-slide, .section, .statement) { background: transparent; color: var(--color-text); }"#))
        #expect(css.contains(#"section[data-background="1"] > :is(.title-slide, .section, .statement) h2 { color: var(--color-heading); }"#))
    }

    @Test func akzentTextBleibtNurWennErReicht() {
        var theme = Theme.standard
        theme.gestaltungswerte["subtitle-color"] = "accent"
        let hell = Hintergrund.css(fuer: deck(.farbe("#ffffff"), theme: theme))
        #expect(hell.contains("section[data-background=\"1\"] > :is(.title-slide, .section, .statement) hgroup > p { color: var(--color-accent); }"))
        let dunkel = Hintergrund.css(fuer: deck(.farbe("#101820"), theme: theme))
        #expect(dunkel.contains("section[data-background=\"1\"] > :is(.title-slide, .section, .statement) hgroup > p { color: var(--color-text-muted); }"))
    }

    @Test func bildBrauchtKeinEigenesCSS() {
        #expect(Hintergrund.css(fuer: deck(.bild("welle.png"), html: titel)).isEmpty)
    }

    @Test func htmlExportSetztDieHintergruende() throws {
        var d = deck(.farbe("#fff8e1"))
        d.slides.append(Slide(id: "t", html: titel, hintergrund: .bild("welle.png"), folienart: .titelfolie))
        let dateien = HTMLExport.dateien(fuer: d)
        let index = String(decoding: try #require(dateien["index.html"]), as: UTF8.self)
        let stil = String(decoding: try #require(dateien["stil.css"]), as: UTF8.self)
        #expect(index.contains(#"data-background="1""#))
        #expect(index.contains(#"<img class="background" src="medien/welle.png" alt="">"#))
        #expect(stil.contains(#"section[data-background="1"] { background: #fff8e1; }"#))
    }

    @Test func regel10BleibtFuerDasHTML() {
        let slide = Slide(id: "s", html: #"<h2 style="color: #ff0000">T</h2>"#, hintergrund: .farbe("#ffffff"))
        #expect(Regelwerk.standard.pruefe(slide).map(\.regel) == [.tokenFarben])
    }
}

@Suite("Agent setzt den Hintergrund")
struct AgentHintergrundTests {
    private func deck() -> Deck {
        var d = Deck(sprache: "de", slides: [
            Slide(id: "t", html: #"<div class="title-slide"><h2>Start</h2></div>"#),
            Slide(id: "s", html: "<h2>Folie</h2>"),
        ])
        d.fuegeMediumHinzu(dateiname: "welle.png", daten: Data([1]))
        return d
    }

    private func setze(_ eingabe: JSONWert, _ d: inout Deck) -> WerkzeugErgebnis {
        var w = AgentWerkzeuge()
        return w.fuehreAus(name: "hintergrund_setzen", eingabe: eingabe, deck: &d)
    }

    @Test func werkzeugIstBeschrieben() {
        #expect(AgentWerkzeuge.definitionen.contains { $0["name"]?.text == "hintergrund_setzen" })
    }

    @Test func farbe() {
        var d = deck()
        let e = setze(["slide_id": "s", "art": "farbe", "farben": ["#101820"]], &d)
        #expect(!e.istFehler)
        #expect(d.slides[1].hintergrund == .farbe("#101820"))
        #expect(e.inhalt["schriftfarben"]?.text == "aufAkzent")
        #expect(e.protokoll == "Hintergrund von Folie 2 geändert")
    }

    @Test func verlauf() {
        var d = deck()
        let e = setze(["slide_id": "s", "art": "verlauf", "farben": ["#ffffff", "#e8eef7"], "richtung": "to-right"], &d)
        #expect(!e.istFehler)
        #expect(d.slides[1].hintergrund == .verlauf("#ffffff", "#e8eef7", richtung: .nachRechts))
    }

    @Test func zuWenigKontrastWirdAbgelehnt() {
        var d = deck()
        let e = setze(["slide_id": "s", "art": "farbe", "farben": ["#777777"]], &d)
        #expect(e.istFehler)
        #expect(e.inhalt["fehler"]?.text == "befund")
        #expect(d.slides[1].hintergrund == nil)
    }

    @Test func bildAufJederFolie() {
        var d = deck()
        #expect(!setze(["slide_id": "t", "art": "bild", "medium": "welle.png", "darstellung": "contain"], &d).istFehler)
        #expect(d.slides[0].hintergrund == .bild("welle.png", darstellung: .einpassen))
        #expect(!setze(["slide_id": "s", "art": "bild", "medium": "welle.png"], &d).istFehler)
        #expect(setze(["slide_id": "t", "art": "bild", "medium": "fehlt.png"], &d).istFehler)
    }

    @Test func entfernen() {
        var d = deck()
        _ = setze(["slide_id": "s", "art": "farbe", "farben": ["#101820"]], &d)
        #expect(!setze(["slide_id": "s", "art": "keiner"], &d).istFehler)
        #expect(d.slides[1].hintergrund == nil)
    }

    @Test func slideLesenNenntDenHintergrund() {
        var d = deck()
        d.setzeHintergrund(.farbe("#101820"), fuer: "s")
        var w = AgentWerkzeuge()
        let e = w.fuehreAus(name: "slide_lesen", eingabe: ["slide_id": "s"], deck: &d)
        #expect(e.inhalt["hintergrund"]?["art"]?.text == "farbe")
        #expect(e.inhalt["hintergrund"]?["farben"]?.liste == ["#101820"])
        let ohne = w.fuehreAus(name: "slide_lesen", eingabe: ["slide_id": "t"], deck: &d)
        #expect(ohne.inhalt["hintergrund"] == .null)
    }
}
