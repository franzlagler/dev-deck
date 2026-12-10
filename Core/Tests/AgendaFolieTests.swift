import Foundation
import Testing
@testable import DevDeckCore

/// Die Agenda ist eine gerahmte Folie: Folienart statt Klasse im HTML, Layout und Nummern legt das Theme fest (ADR 0047).
@Suite("Agenda als gerahmte Folie")
struct AgendaFolieTests {
    private let deck = Deck(sprache: "de", slides: [])
    private func css(_ werte: [String: String] = [:]) -> String { Gestaltung.css(fuer: Theme(name: "T", gestaltung: werte)) }

    @Test func folienartAgenda() {
        #expect(Folienart.allCases == [.standard, .titelfolie, .agenda, .section, .statement, .vollbild])
        #expect(Folienart.agenda.klasse == nil)
        #expect(Folienart.agenda.name == "Agenda")
        // „Standard“ heißt in der Oberfläche „Frei“: Dort entscheidet das HTML (ADR 0047).
        #expect(Folienart.standard.name == "Frei")
        Lokalisierung.$ueberschrieben.withValue("en") { #expect(Folienart.standard.name == "Free") }
    }

    @Test func vorlageLegtEineAgendaFolieAn() {
        #expect(Vorlage.agenda.folienart == .agenda)
        var d = deck
        let id = d.neueSlide(nach: nil, vorlage: .agenda)
        #expect(d.slides.first { $0.id == id }?.folienart == .agenda)
        // Das HTML ist nur Inhalt: Titel und eine einfache Liste, ohne Klasse.
        let html = Vorlage.agenda.html(in: deck)
        #expect(html.contains("<ol>") && !html.contains(#"class="agenda""#))
    }

    @Test func dasGeruestMarkiertDieListe() {
        let slide = Slide(id: "a", html: "<h2>Agenda</h2>\n<ol>\n  <li>Eins</li>\n</ol>", folienart: .agenda)
        let html = FolienGeruest.dokument(fuer: slide, in: Deck(sprache: "de", slides: [slide]))
        #expect(html.contains(#"<ol class="agenda" role="list">"#))
        // Auf einer freien Folie bleibt dieselbe Liste eine gewöhnliche Liste.
        let frei = Slide(id: "b", html: "<h2>Liste</h2>\n<ol>\n  <li>Eins</li>\n</ol>")
        #expect(!FolienGeruest.dokument(fuer: frei, in: Deck(sprache: "de", slides: [frei])).contains(#"class="agenda""#))
    }

    @Test func aeltereAgendaMitKlasseWirdZurFolienart() {
        let (html, art) = Folienart.uebernimm(aus: #"<h2>Agenda</h2><ol class="agenda"><li>Eins</li></ol>"#)
        #expect(art == .agenda)
        #expect(html == "<h2>Agenda</h2><ol><li>Eins</li></ol>")
        #expect(Slide(id: "a", html: #"<h2>Agenda</h2><ol class="agenda"><li>Eins</li></ol>"#).wirksameFolienart == .agenda)
        // Eine gewöhnliche Liste bleibt frei.
        #expect(Folienart.uebernimm(aus: "<h2>T</h2><ol><li>x</li></ol>").art == nil)
    }

    @Test func unterzeileJePunktIstOptional() {
        let html = "<h2>Agenda</h2>\n<ol>\n  <li>Einführung<p>Ziele und Rahmen</p></li>\n  <li>Architektur</li>\n</ol>"
        let slide = Slide(id: "a", html: html, folienart: .agenda)
        #expect(Regelwerk.standard.pruefe(slide).isEmpty)
        // Die Unterzeile steht gedämpft unter dem Haupttext, in der zweiten Spalte.
        let stil = FolienGeruest.folienStil
        #expect(stil.contains(".agenda > li > p { grid-column: 2; margin: 0; color: var(--color-text-muted); }"))
    }

    @Test func senkrechtIstDerStandard() {
        let option = GestaltungsSchema.option("agenda-direction")
        #expect(option?.bereich == "Agenda")
        #expect(option?.auswahl.map(\.wert) == ["vertical", "horizontal"])
        #expect(option?.standardwert == "vertical")
        #expect(!css().contains("repeat(auto-fit"))
        // Senkrecht: Zahl links neben dem Text.
        #expect(FolienGeruest.folienStil.contains(".agenda > li { counter-increment: agenda; display: grid; grid-template-columns: max-content 1fr;"))
    }

    @Test func waagerechtMitGrosserZahlLinks() {
        let stil = css(["agenda-direction": "horizontal", "agenda-number-size": "xl"])
        // Alle Einträge gleich breit, der Spaltenabstand, links bündig; zu viele brechen in die nächste Zeile um.
        #expect(stil.contains(".agenda { display: flex; flex-direction: row; flex-wrap: wrap; gap: var(--space-gap);"))
        #expect(!stil.contains("auto-fit") && !stil.contains("auto-fill"))
        // Die Zahl bestimmt die Größe: Titel und Untertitel sind Anteile davon und wachsen und schrumpfen mit ihr.
        #expect(stil.contains("font-size: calc(var(--size-xl) * 0.6);"))
        #expect(stil.contains(".agenda > li::before { grid-row: 1; align-self: center; font-size: 3.2em; line-height: 0.75; min-width: 1em; }"))
        // Mit Untertitel spannt die Zahl beide Zeilen, ein Titel allein steht mittig zur Zahl.
        #expect(stil.contains(".agenda > li:has(> p)::before { grid-row: 1 / span 2; }"))
        // Jeder Eintrag steht in einer Zeile, wird nie abgeschnitten, und der Titel ist fett.
        #expect(stil.contains(".agenda > li { align-items: center; white-space: nowrap; font-weight: 700; }"))
        #expect(!stil.contains("overflow: hidden"))
        #expect(stil.contains(".agenda > li > p { font-size: 0.8em; font-weight: 400; }"))
        // Die Zahl steht links neben Titel und Untertitel, nicht darüber.
        #expect(!stil.contains("flex-direction: column"))
    }

    @Test func aufbauZahlLinksIstDerStandard() throws {
        let option = try #require(GestaltungsSchema.option("agenda-horizontal-layout"))
        #expect(option.bereich == "Agenda" && option.standardwert == "side")
        #expect(option.auswahl.map(\.wert) == ["side", "top"])
        let stil = css(["agenda-direction": "horizontal"])
        #expect(stil.contains(".agenda > li::before { grid-row: 1; align-self: center;"))
    }

    @Test func aufbauZahlObenStelltDieZahlUeberTitelUndUntertitel() {
        let stil = css(["agenda-direction": "horizontal", "agenda-horizontal-layout": "top"])
        #expect(stil.contains(".agenda > li { grid-template-columns: minmax(0, 1fr); row-gap: 0.15em; }"))
        #expect(stil.contains(".agenda > li::before { grid-row: auto; grid-column: 1; font-size: 2.2em; line-height: 1; }"))
        #expect(stil.contains(".agenda > li > p { grid-column: 1; font-size: 0.8em; font-weight: 400; }"))
        // Auch hier gibt die Zahl die Größe vor.
        #expect(stil.contains("calc(var(--size-lg) * 0.6)"))
        #expect(!stil.contains("span 2"))
    }

    @Test func aufbauGiltNurWaagerecht() {
        let stil = css(["agenda-direction": "vertical", "agenda-horizontal-layout": "top"])
        #expect(!stil.contains("minmax(0, 1fr); row-gap"))
        #expect(!stil.contains("auto-fill"))
    }

    @Test func breiteNachInhaltIstDerStandard() throws {
        let option = try #require(GestaltungsSchema.option("agenda-horizontal-width"))
        #expect(option.bereich == "Agenda" && option.standardwert == "content")
        #expect(option.auswahl.map(\.wert) == ["content", "equal"])
        // Jeder Eintrag so breit wie sein Text, überall derselbe Abstand; zu viele brechen um.
        #expect(css(["agenda-direction": "horizontal"]).contains(".agenda { display: flex; flex-direction: row; flex-wrap: wrap; gap: var(--space-gap);"))
    }

    @Test func breiteGleichNimmtDenLaengstenEintrag() {
        let stil = css(["agenda-direction": "horizontal", "agenda-horizontal-width": "equal"])
        #expect(stil.contains(".agenda { display: grid; grid-auto-flow: column; grid-auto-columns: 1fr; width: max-content; max-width: 100%; gap: var(--space-gap);"))
        #expect(!stil.contains("flex-wrap"))
    }

    @Test func breiteGiltNurWaagerecht() {
        let stil = css(["agenda-direction": "vertical", "agenda-horizontal-width": "equal"])
        #expect(!stil.contains("grid-auto-columns"))
    }

    @Test func waagerechtSkaliertMitDerZahlengroesse() {
        #expect(css(["agenda-direction": "horizontal", "agenda-number-size": "md"]).contains("calc(var(--size-md) * 0.6)"))
        #expect(css(["agenda-direction": "horizontal", "agenda-number-size": "xl"]).contains("calc(var(--size-xl) * 0.6)"))
    }

    /// Senkrecht und waagerecht haben denselben Eintrag: fetter Titel, normaler Untertitel, große Zahl links über beide Zeilen.
    @Test func senkrechtUndWaagerechtHabenDenselbenEintrag() {
        for richtung in ["vertical", "horizontal"] {
            let stil = css(["agenda-direction": richtung])
            #expect(stil.contains("font-size: calc(var(--size-lg) * 0.6);"), "\(richtung)")
            #expect(stil.contains("align-items: center;"), "\(richtung)")
            #expect(stil.contains("font-weight: 700; }"), "\(richtung)")
            #expect(stil.contains(".agenda > li::before { grid-row: 1; align-self: center; font-size: 3.2em; line-height: 0.75; min-width: 1em; }"), "\(richtung)")
            #expect(stil.contains(".agenda > li:has(> p)::before { grid-row: 1 / span 2; }"), "\(richtung)")
            #expect(stil.contains(".agenda > li > p { font-size: 0.8em; font-weight: 400; }"), "\(richtung)")
        }
        // Nur waagerecht stehen die Einträge in einer Zeile und nebeneinander.
        #expect(!css(["agenda-direction": "vertical"]).contains("white-space: nowrap"))
        #expect(css(["agenda-direction": "horizontal"]).contains("white-space: nowrap"))
    }

    /// Hat kein Eintrag einen Untertitel, ist der Titel größer (1,5-mal); die Zahl behält ihre Größe.
    @Test func ohneUntertitelIstDerTitelGroesser() {
        for richtung in ["vertical", "horizontal"] {
            let stil = css(["agenda-direction": richtung])
            #expect(stil.contains(".agenda:not(:has(> li > p)) { font-size: calc(var(--size-lg) * 0.9); }"), "\(richtung)")
            #expect(stil.contains(".agenda:not(:has(> li > p)) > li::before { font-size: 2.1em; }"), "\(richtung)")
        }
        let oben = css(["agenda-direction": "horizontal", "agenda-horizontal-layout": "top"])
        #expect(oben.contains(".agenda:not(:has(> li > p)) > li::before { font-size: 1.5em; }"))
    }

    @Test func kleinereStufeMachtAuchDenTextKleiner() {
        // Der Text ist ein Anteil der Größenstufe der Zahl: Eine kleinere Stufe verkleinert alles, nicht nur die Zahl.
        #expect(css(["agenda-number-size": "sm"]).contains("calc(var(--size-sm) * 0.6)"))
        #expect(css(["agenda-number-size": "md"]).contains("calc(var(--size-md) * 0.6)"))
        #expect(css(["agenda-number-size": "xl"]).contains("calc(var(--size-xl) * 0.6)"))
    }

    @Test func zahlenformate() {
        // Römische Zahlen (I., II.) gibt es nicht mehr; ein gespeicherter Wert fällt auf die Standardzählung zurück.
        #expect(GestaltungsSchema.option("agenda-numbers")?.auswahl.map(\.wert) == ["decimal", "leading-zero", "alpha", "dash", "custom"])
        #expect(Theme(name: "T", gestaltung: ["agenda-numbers": "roman"]).gestaltung("agenda-numbers") == "decimal")
        #expect(css(["agenda-numbers": "alpha"]).contains(#"content: counter(agenda, upper-alpha) "." / """#))
        #expect(css(["agenda-numbers": "leading-zero"]).contains(#"content: counter(agenda, decimal-leading-zero) / """#))
        // Eigenes Format: {n} ist die Zahl, alles andere steht, wie es ist.
        let eigen = css(["agenda-numbers": "custom", "agenda-marker": "No. {n}"])
        #expect(eigen.contains(#"content: "No. " counter(agenda) / """#))
        #expect(css(["agenda-numbers": "custom", "agenda-marker": "{n} /"]).contains(#"content: counter(agenda) " /" / """#))
        // Ohne {n} wie bisher ein festes Zeichen.
        #expect(css(["agenda-numbers": "custom", "agenda-marker": "▸"]).contains(#"content: "▸" / """#))
    }

    @Test func eigenesFormatWirdGeprueft() {
        func marker(_ wert: String) -> String { Theme(name: "T", gestaltung: ["agenda-marker": wert]).gestaltung("agenda-marker") }
        #expect(marker("No. {n}") == "No. {n}")
        #expect(marker("// {n}") == "// {n}")
        for ungueltig in ["", "{x}", "{n", "n}", #"x" } body { color: red"#, "a\\b", "<b>", "a;b", "a\nb", String(repeating: "a", count: 13)] {
            #expect(marker(ungueltig) == "→", "\(ungueltig)")
        }
    }

    @Test func schriftDerMarker() {
        #expect(GestaltungsSchema.option("agenda-number-font")?.auswahl.map(\.wert) == ["text", "heading", "code"])
        #expect(css(["agenda-number-font": "heading"]).contains("font-family: var(--font-heading);"))
        #expect(css(["agenda-number-font": "code"]).contains("font-family: var(--font-code);"))
        #expect(css(["agenda-number-font": "text"]).contains("font-family: inherit;"))
    }

    @Test func groessederZahl() {
        let option = GestaltungsSchema.option("agenda-number-size")
        // Größer als XL ist die Zahl zu groß für eine Folie.
        #expect(option?.auswahl.map(\.wert) == ["sm", "md", "lg", "xl"])
        #expect(option?.standardwert == "lg")
        #expect(css(["agenda-number-size": "xl"]).contains(".agenda { font-size: calc(var(--size-xl) * 0.6); gap: var(--space-block); }"))
        // Ein älteres Theme mit 2XL bekommt XL, nicht die Standardgröße.
        #expect(Theme(name: "T", gestaltung: ["agenda-number-size": "2xl"]).gestaltung("agenda-number-size") == "xl")
    }

    @Test func themesOhneNeueOptionenSehenAusWieVorher() {
        // Ältere Themes kennen weder Richtung noch Größe: Es gilt senkrecht und die bisherige Größe.
        let alt = Theme(name: "T", gestaltung: ["agenda-numbers": "leading-zero", "agenda-number-color": "accent"])
        #expect(alt.gestaltung("agenda-direction") == "vertical")
        #expect(alt.gestaltung("agenda-number-size") == "lg")
    }

    @Test func hilfslinienGehoerenInDenReiterDiagramme() {
        #expect(GestaltungsSchema.option("chart-grid") != nil)
        #expect(!GestaltungsSchema.bereicheInVorlagen.contains("Diagramme"))
        #expect(GestaltungsSchema.bereicheInVorlagen.contains("Agenda"))
    }

    @Test func agendaStehtImAuswahlmenueAnZweiterStelle() {
        #expect(GestaltungsSchema.bereicheInVorlagen.first == "Titelfolie")
        #expect(GestaltungsSchema.bereicheInVorlagen.dropFirst().first == "Agenda")
    }

    /// Breite eines Eintrags: der längere von Titel (fett, etwas breiter) und Untertitel (0,8 so groß).
    private func breiten(_ html: String) -> [Double] {
        HTMLFragment(html).elemente("li").map { li in
            let untertitel = li.nachfahren("p").first?.normalisierterText ?? ""
            let titel = li.normalisierterText.replacingOccurrences(of: untertitel, with: "")
            return max(Double(titel.count) * 1.1, Double(untertitel.count) * 0.8)
        }
    }

    @Test func musterfolieZeigtBeiNachInhaltDeutlichUnterschiedlicheBreiten() {
        let breiten = breiten(GestaltungsSchema.musterfolie(fuer: "Agenda").html)
        #expect(breiten.count == 4)
        #expect(breiten.max()! / breiten.min()! >= 2.5)
    }

    @Test func musterfolieZeigtBeiGleichBreitAehnlichLangeEintraege() {
        let breiten = breiten(GestaltungsSchema.musterfolie(fuer: "Agenda", agendaGleichBreit: true).html)
        #expect(breiten.count == 4)
        #expect(breiten.max()! / breiten.min()! <= 1.25)
        // Andere Bereiche ändert die Angabe nicht.
        #expect(GestaltungsSchema.musterfolie(fuer: "Statement", agendaGleichBreit: true) == GestaltungsSchema.musterfolie(fuer: "Statement"))
    }

    @Test func musterfolieOhneUntertitelZeigtNurTitel() {
        for gleich in [false, true] {
            let html = GestaltungsSchema.musterfolie(fuer: "Agenda", agendaGleichBreit: gleich, agendaMitUntertitel: false).html
            #expect(!html.contains("<li><p>") && HTMLFragment(html).elemente("li").allSatisfy { $0.nachfahren("p").isEmpty }, "gleich \(gleich)")
            let breiten = HTMLFragment(html).elemente("li").map { Double($0.normalisierterText.count) * 1.1 }
            #expect(breiten.count == 4)
            // Auch ohne Untertitel unterscheiden sich „Nach Inhalt“ und „Gleich breit“ in der Länge der Einträge.
            if gleich { #expect(breiten.max()! / breiten.min()! <= 1.25) } else { #expect(breiten.max()! / breiten.min()! >= 2.5) }
        }
    }

    @Test func musterfolieMitUntertitelBleibtWieBisher() {
        #expect(GestaltungsSchema.musterfolie(fuer: "Agenda", agendaMitUntertitel: true) == GestaltungsSchema.musterfolie(fuer: "Agenda"))
        #expect(GestaltungsSchema.musterfolie(fuer: "Agenda").html.contains("<p>"))
    }
}
