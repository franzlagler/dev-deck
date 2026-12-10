import Foundation
import Testing
@testable import DevDeckCore

/// Balken- und Donutdiagramme: Die Quelle ist eine Tabelle, das Gerüst zeichnet das SVG (ADR 0042).
@Suite("Diagramme")
struct DiagrammeTests {
    private let balken = """
    <table class="chart-bar">
      <caption>Umsatz je Quartal</caption>
      <tr><td></td><th scope="col">2025</th></tr>
      <tr><th scope="row">Q1</th><td>30</td></tr>
      <tr><th scope="row">Q2</th><td>50</td></tr>
      <tr><th scope="row">Q3</th><td>38</td></tr>
      <tr><th scope="row">Q4</th><td>62</td></tr>
    </table>
    """
    private let zweiReihen = """
    <table class="chart-bar">
      <caption>Nutzer</caption>
      <tr><td></td><th scope="col">Web</th><th scope="col">App</th></tr>
      <tr><th scope="row">Jan</th><td>10</td><td>5</td></tr>
      <tr><th scope="row">Feb</th><td>20</td><td>15</td></tr>
      <tr><th scope="row">Mär</th><td>30</td><td>25</td></tr>
    </table>
    """
    private let donut = """
    <table class="chart-donut">
      <caption>Anteile</caption>
      <tr><td></td><th scope="col">Anteil</th></tr>
      <tr><th scope="row">Alpha</th><td>50</td></tr>
      <tr><th scope="row">Beta</th><td>25</td></tr>
      <tr><th scope="row">Gamma</th><td>25</td></tr>
    </table>
    """

    private func anzahl(_ teil: String, in text: String) -> Int { text.components(separatedBy: teil).count - 1 }

    // MARK: Zahlen und Skala

    @Test func zahlenNachSprache() {
        #expect(Diagramme.zahl("1.234,5", sprache: "de") == 1234.5)
        #expect(Diagramme.zahl("1,5", sprache: "de") == 1.5)
        #expect(Diagramme.zahl("1,234.5", sprache: "en") == 1234.5)
        #expect(Diagramme.zahl("12 %", sprache: "de") == 12)
        #expect(Diagramme.zahl(" 30 ", sprache: "de") == 30)
        #expect(Diagramme.zahl("-3", sprache: "de") == -3)
        #expect(Diagramme.zahl("abc", sprache: "de") == nil)
        #expect(Diagramme.zahl("", sprache: "de") == nil)
    }

    @Test func skalaMitRundenSchritten() {
        #expect(Diagramme.skala(minimum: 0, maximum: 62).marken == [0, 20, 40, 60, 80])
        #expect(Diagramme.skala(minimum: 0, maximum: 100).marken == [0, 20, 40, 60, 80, 100])
        #expect(Diagramme.skala(minimum: 0, maximum: 7).marken == [0, 2, 4, 6, 8])
        #expect(Diagramme.skala(minimum: -5, maximum: 12).marken.first! <= -5)
        #expect(Diagramme.skala(minimum: 0, maximum: 0).marken.count >= 2)
    }

    // MARK: Daten

    @Test func tabelleWirdGelesen() throws {
        let daten = try #require(Diagramme.daten(aus: HTMLFragment(zweiReihen).wurzel.kinder("table")[0], sprache: "de"))
        #expect(daten.titel == "Nutzer")
        #expect(daten.kategorien == ["Jan", "Feb", "Mär"])
        #expect(daten.reihen.map(\.name) == ["Web", "App"])
        #expect(daten.reihen[1].werte == [5, 15, 25])
    }

    @Test func keineZahlGibtKeineDaten() {
        let kaputt = #"<table class="chart-bar"><tr><td></td><th scope="col">A</th></tr><tr><th scope="row">x</th><td>viel</td></tr></table>"#
        #expect(Diagramme.daten(aus: HTMLFragment(kaputt).wurzel.kinder("table")[0], sprache: "de") == nil)
    }

    // MARK: Darstellung

    @Test func balkenWerdenGezeichnetUndTabelleVersteckt() {
        let html = Diagramme.bereite(balken)
        #expect(html.contains("<svg"))
        #expect(html.contains(#"aria-hidden="true""#))
        #expect(anzahl(#"class="bar""#, in: html) == 4)
        #expect(html.contains("visually-hidden"))
        #expect(html.contains("<caption>Umsatz je Quartal</caption>"))
        for wert in ["30", "50", "38", "62"] { #expect(html.contains(">\(wert)</text>"), "\(wert)") }
    }

    @Test func nurFarbenAusDemTheme() {
        for quelle in [balken, zweiReihen, donut] {
            let html = Diagramme.bereite(quelle)
            let svg = String(html[html.range(of: "<svg")!.lowerBound..<html.range(of: "</svg>", options: .backwards)!.upperBound])
            #expect(!svg.contains("#"), "feste Farbe")
            #expect(!svg.contains("rgb"), "feste Farbe")
            #expect(svg.contains("var(--color-"))
        }
    }

    @Test func horizontalUndGestapeltSindEigeneKlassen() {
        let horizontal = Diagramme.bereite(balken.replacingOccurrences(of: "chart-bar", with: "chart-bar-horizontal"))
        #expect(anzahl(#"class="bar""#, in: horizontal) == 4)
        let gestapelt = Diagramme.bereite(zweiReihen.replacingOccurrences(of: "chart-bar", with: "chart-bar-stacked"))
        #expect(anzahl(#"class="bar""#, in: gestapelt) == 6)
    }

    @Test func liniendiagrammGibtEsVorerstNicht() {
        // ADR 0044: Eine Tabelle mit chart-line bleibt eine gewöhnliche Tabelle.
        let tabelle = balken.replacingOccurrences(of: "chart-bar", with: "chart-line")
        #expect(Diagramme.bereite(tabelle) == tabelle)
        #expect(!Klassen.katalog.map(\.name).contains("chart-line"))
        #expect(!AgentKontext.systemPrompt.contains("chart-line"))
        #expect(!FolienElement.allCases.map(\.name).contains("Liniendiagramm"))
    }

    @Test func balkenHabenAbgerundeteEnden() {
        // Der Radius kommt aus dem Theme; kleiner als die halbe Balkenbreite.
        let rund = Diagramme.bereite(balken, radius: 12)
        let eckig = Diagramme.bereite(balken, radius: 0)
        #expect(rund.contains(" A 12.0 12.0 "))
        #expect(!eckig.contains(" A "))
        #expect(rund.contains("<path class=\"bar\""))
    }

    @Test func donutSegmenteFolgenDemRadius() {
        let rund = Diagramme.bereite(donut, radius: 12)
        let eckig = Diagramme.bereite(donut, radius: 0)
        // Runde Ecken sind echte Bögen im Pfad; der Rahmen kommt aus dem Stylesheet, nicht aus einer Kontur im Pfad.
        #expect(rund.contains(" A 12.0 12.0 0 0 1 "))
        #expect(!eckig.contains(" A 12.0 12.0 "))
        #expect(!rund.contains("stroke"))
        #expect(rund.components(separatedBy: "class=\"segment\"").count == 4)
    }

    @Test func nulllinieLiegtUeberDenBalken() {
        // Bei 0 liegt nur die dickere Nulllinie, und sie wird nach den Balken gezeichnet.
        for art in [balken, balken.replacingOccurrences(of: "chart-bar", with: "chart-bar-horizontal")] {
            let html = Diagramme.bereite(art)
            #expect(anzahl("class=\"nulllinie\"", in: html) == 1)
            let linie = html.range(of: "class=\"nulllinie\"")!.lowerBound
            let letzterBalken = html.range(of: "class=\"bar\"", options: .backwards)!.lowerBound
            #expect(linie > letzterBalken)
        }
    }

    @Test func diagrammeHabenKeinenSchatten() {
        for html in [balken, balken.replacingOccurrences(of: "chart-bar", with: "chart-bar-horizontal"), donut, balken.replacingOccurrences(of: "chart-bar", with: "chart-bar-stacked")] {
            #expect(!Diagramme.bereite(html).contains("schatten"))
        }
        #expect(!FolienGeruest.folienStil.contains(".schatten"))
    }

    @Test func beschriftungIstVerschiebbar() {
        func titel(_ html: String) -> String {
            let h = Diagramme.bereite(html)
            return String(h[h.range(of: #"class="titel""#)!.lowerBound...].prefix(100))
        }
        func mit(_ klasse: String, in html: String) -> String { html.replacingOccurrences(of: "<caption>", with: #"<caption class="\#(klasse)">"#) }
        // Die Lage richtet sich nach der Breite der Zeichnung: Balken füllen die Folie, der Donut ist schmaler.
        func breite(_ quelle: String) -> Double {
            let rest = Diagramme.bereite(quelle).components(separatedBy: #"viewBox="0 0 "#)[1]
            return Double(rest.prefix { $0.isNumber })!
        }
        // Beim Donut sitzt „mittig“ auf der Mitte des Rings, nicht der Zeichnung (siehe donutBeschriftungSitztMittigUeberDemRing).
        for quelle in [balken, balken.replacingOccurrences(of: "chart-bar", with: "chart-bar-horizontal")] {
            let b = breite(quelle)
            #expect(titel(quelle).contains(#"x="0""#), "links ist der Standard")
            #expect(titel(mit("push-left", in: quelle)).contains(#"x="0""#))
            let mitte = titel(mit("push-center", in: quelle))
            #expect(mitte.contains(#"x="\#(b / 2)""#) && mitte.contains(#"text-anchor="middle""#))
            let rechts = titel(mit("push-right", in: quelle))
            #expect(rechts.contains(#"x="\#(b)""#) && rechts.contains(#"text-anchor="end""#))
        }
    }

    /// Mit `push-center` steht die Beschriftung des Donuts mittig über dem Ring, nicht mittig über der Zeichnung: Die Beschriftungen der
    /// Segmente links und rechts sind verschieden breit, die Mitte der Zeichnung liegt dann neben der Mitte des Rings.
    @Test func donutBeschriftungSitztMittigUeberDemRing() throws {
        func zahl(_ html: String, nach marke: String) -> Double? {
            guard let r = html.range(of: marke) else { return nil }
            return Double(html[r.upperBound...].prefix { $0.isNumber || $0 == "." })
        }
        func quelle(_ titel: String) -> String {
            // Alpha steht rechts vom Ring, der lange Name links: Die Zeichnung ist links und rechts verschieden breit.
            """
            <table class="chart-donut">
              <caption class="push-center">\(titel)</caption>
              <tr><td></td><th scope="col">Anteil</th></tr>
              <tr><th scope="row">Alpha</th><td>50</td></tr>
              <tr><th scope="row">Ein sehr langer Name links</th><td>25</td></tr>
              <tr><th scope="row">Gamma</th><td>25</td></tr>
              <tfoot><tr><th scope="row">Gesamt</th><td>100</td></tr></tfoot>
            </table>
            """
        }
        let html = Diagramme.bereite(quelle("Anteile"))
        let ringMitte = try #require(zahl(html, nach: #"class="summe" x=""#))
        let titelX = try #require(zahl(html, nach: #"class="titel" x=""#))
        let breite = try #require(zahl(html, nach: #"viewBox="0 0 "#))
        let titelBreite = Diagramme.textBreite("Anteile", fett: true)
        #expect(abs(titelX - ringMitte) < 0.2, "mittig über dem Ring")
        #expect(titelX - titelBreite / 2 >= 0 && titelX + titelBreite / 2 <= breite, "bleibt in der Zeichnung")
        #expect(html.contains(#"text-anchor="middle""#))

        // Eine Beschriftung, die breiter ist als der Platz links vom Ring, rutscht nach rechts, statt abgeschnitten zu werden.
        let lang = "Anteile der Segmente am Gesamtvolumen im letzten Jahr"
        let breit = Diagramme.bereite(quelle(lang))
        let breitX = try #require(zahl(breit, nach: #"class="titel" x=""#))
        let breitBreite = try #require(zahl(breit, nach: #"viewBox="0 0 "#))
        let w = Diagramme.textBreite(lang, fett: true)
        #expect(breitX - w / 2 >= -0.5 && breitX + w / 2 <= breitBreite + 0.5)
    }

    @Test func beschriftungAmEndeStehtUnterDemDiagramm() {
        let unten = balken.replacingOccurrences(of: "<caption>Umsatz je Quartal</caption>\n", with: "")
            .replacingOccurrences(of: "</table>", with: "  <caption>Umsatz je Quartal</caption>\n</table>")
        let html = Diagramme.bereite(unten)
        #expect(html.contains("Umsatz je Quartal</text>"))
        // Unter dem Diagramm: außerhalb der Zeichenfläche (y über 620), oben bleibt Platz für die Werte.
        let titel = String(html[html.range(of: #"class="titel""#)!.lowerBound...].prefix(100))
        let y = Double(titel.components(separatedBy: #"y=""#)[1].prefix { $0 != "\"" })!
        #expect(y > 620)
        #expect(html.contains(#"viewBox="0 0 1728 680""#))
        // Oben steht die Beschriftung weiter bei y 40.
        let oben = Diagramme.bereite(balken)
        #expect(oben.contains(#"class="titel" x="0" y="40""#))
    }

    @Test func pushBottomAnDerBeschriftungSetztSieUnterDasDiagramm() {
        let html = Diagramme.bereite(balken.replacingOccurrences(of: "<caption>", with: #"<caption class="push-bottom">"#))
        let titel = String(html[html.range(of: #"class="titel""#)!.lowerBound...].prefix(100))
        #expect(Double(titel.components(separatedBy: #"y=""#)[1].prefix { $0 != "\"" })! > 620)
        // Zusammen mit push-center: unten und mittig.
        let mitte = Diagramme.bereite(balken.replacingOccurrences(of: "<caption>", with: #"<caption class="push-bottom push-center">"#))
        #expect(mitte.contains(#"text-anchor="middle""#) && mitte.contains(#"viewBox="0 0 1728 680""#))
    }

    @Test func anordnungsklassenGehenAufDasDiagrammUeber() {
        // push-bottom und push-right wirken auf das sichtbare Diagramm, nicht auf die versteckte Tabelle.
        let html = Diagramme.bereite(balken.replacingOccurrences(of: #"class="chart-bar""#, with: #"class="chart-bar push-bottom push-right""#))
        #expect(html.hasPrefix(#"<div class="chart push-bottom push-right">"#))
        #expect(html.contains(#"<table class="chart-bar visually-hidden">"#))
        // Ohne weitere Klassen bleibt es beim bisherigen Aufbau.
        #expect(Diagramme.bereite(balken).hasPrefix(#"<div class="chart">"#))
        // Das Stylesheet überschreibt den oberen Außenrand nicht: sonst wirkte margin-top: auto nicht.
        #expect(FolienGeruest.folienStil.contains(".chart { margin-bottom: var(--space-block); }"))
        #expect(!FolienGeruest.folienStil.contains(".chart { margin: 0 0 var(--space-block); }"))
    }

    @Test func titelUndInhaltSitzenBuendig() {
        func zahlAttribut(_ attribut: String, in text: String) -> Double {
            let rest = text[text.range(of: "\(attribut)=\"")!.upperBound...]
            return Double(rest.prefix { $0 != "\"" })!
        }
        // Senkrechte Balken: Die Achsenbeschriftung rückt mit kurzen Zahlen nahe an den Titel, nicht auf 150.
        let balkenHtml = Diagramme.bereite(balken)
        let gitter = String(balkenHtml[balkenHtml.range(of: #"class="gitter""#)!.lowerBound...])
        #expect(zahlAttribut("x1", in: gitter) < 120)
        #expect(zahlAttribut("x1", in: gitter) >= 60)
        // Waagerecht: Die Kategorienamen bestimmen die Breite.
        let waagerecht = Diagramme.bereite(balken.replacingOccurrences(of: "chart-bar", with: "chart-bar-horizontal"))
        let nulllinie = String(waagerecht[waagerecht.range(of: #"class="nulllinie""#)!.lowerBound...])
        #expect(zahlAttribut("x1", in: nulllinie) == 90)
        // Auch beim Donut steht die Beschriftung standardmäßig links (verschiebbar, siehe unten).
        let donutHtml = Diagramme.bereite(donut)
        let titel = String(donutHtml[donutHtml.range(of: #"class="titel""#)!.lowerBound...].prefix(120))
        #expect(titel.contains(#"x="0""#) && !titel.contains("text-anchor"))
        // Balken: der Titel steht links.
        #expect(balkenHtml.contains(#"class="titel" x="0""#))
    }

    @Test func balkenUndSegmenteHabenEinenKraeftigenRahmen() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains(".chart :is(.bar, .segment, .legende) { stroke: var(--color-chart-border); stroke-width: var(--border-width);"))
    }

    @Test func donutLueckeWaechstMitDemRahmen() {
        func start(_ luecke: Double) -> String {
            let html = Diagramme.bereite(donut, radius: 12, luecke: luecke)
            return String(html[html.range(of: "class=\"segment\" d=\"M ")!.upperBound...].prefix(20))
        }
        #expect(start(8) != start(30))
        var theme = Theme.standard
        theme.werte["border-width"] = "8px"
        #expect(FolienGeruest.donutLuecke(in: theme) == 16)
        theme.werte["border-width"] = "0px"
        #expect(FolienGeruest.donutLuecke(in: theme) == 8)
    }

    @Test func donutMitWinzigemSegmentBleibtZeichenbar() {
        let klein = donut.replacingOccurrences(of: "<td>25</td></tr>\n    </table>", with: "<td>0.01</td></tr>\n    </table>")
        #expect(Diagramme.bereite(klein, radius: 12).contains("class=\"segment\""))
    }

    @Test func nulllinieHatKeineHilfslinieDarunter() {
        // Bei 0 liegt nur die dickere Nulllinie, nicht zusätzlich eine Hilfslinie.
        let html = Diagramme.bereite(balken)
        #expect(anzahl("class=\"nulllinie\"", in: html) == 1)
        #expect(!html.contains("class=\"gitter\" x1=\"") || !html.contains(">0</text>") || anzahl("class=\"gitter\"", in: html) == anzahl("class=\"achse\"", in: html) - 5)
    }

    private let donutMitSumme = """
    <table class="chart-donut">
      <caption>Umsatz</caption>
      <tr><td></td><th scope="col">Anteil</th></tr>
      <tr><th scope="row">Nord</th><td>12</td></tr>
      <tr><th scope="row">Süd</th><td>8</td></tr>
      <tfoot><tr><th scope="row">Gesamt</th><td>20 Mio. €</td></tr></tfoot>
    </table>
    """

    /// Der Gesamtwert ist ein Wert, kein Stil: Er steht in der `<tfoot>`-Zeile der Tabelle (Beschriftung und Text frei gewählt).
    @Test func donutZeigtDenGesamtwertAusDerFusszeile() {
        let html = Diagramme.bereite(donutMitSumme)
        #expect(html.contains(#"class="summe""#) && html.contains(">20 Mio. €</text>"))
        #expect(html.contains(#"class="achse""#) && html.contains(">Gesamt</text>"))
        // Die Fußzeile ist keine Kategorie: zwei Segmente, die Summe der Anteile bleibt 12 + 8.
        #expect(anzahl(#"class="segment""#, in: html) == 2)
        #expect(html.contains("Nord 60 %") && html.contains("Süd 40 %"))
        // Die Tabelle mit der Fußzeile bleibt für Screenreader erhalten.
        #expect(html.contains("<tfoot>"))
    }

    @Test func donutOhneFusszeileHatNichtsInDerMitte() {
        let html = Diagramme.bereite(donut)
        #expect(!html.contains(#"class="summe""#) && !html.contains(">Gesamt</text>") && !html.contains(">Total</text>"))
    }

    @Test func fusszeileBeiBalkenIstKeineKategorie() {
        let mit = balken.replacingOccurrences(of: "</table>", with: #"<tfoot><tr><th scope="row">Summe</th><td>180</td></tr></tfoot></table>"#)
        let html = Diagramme.bereite(mit)
        #expect(anzahl(#"class="bar""#, in: html) == anzahl(#"class="bar""#, in: Diagramme.bereite(balken)))
        #expect(!html.contains(">Summe</text>"))
    }

    /// Der Donut ist so breit wie Ring und Beschriftungen, nicht so breit wie die Folie: Er sitzt links unter der Beschriftung und
    /// lässt sich mit push-center oder push-right verschieben.
    @Test func donutIstSchmalUndSitztLinks() throws {
        let html = Diagramme.bereite(donut)
        let rest = try #require(html.components(separatedBy: #"viewBox="0 0 "#).dropFirst().first)
        let breite = try #require(Int(rest.prefix { $0.isNumber }))
        #expect(breite < 1728 && breite >= 600)
        #expect(html.contains("width: \(breite)px; max-width: 100%"))
        #expect(html.contains(#"class="titel" x="0""#))
        let mitte = Diagramme.bereite(donut.replacingOccurrences(of: #"class="chart-donut""#, with: #"class="chart-donut push-center""#))
        #expect(mitte.contains(#"<div class="chart push-center">"#))
        // Balken füllen weiter die Breite.
        #expect(!Diagramme.bereite(balken).contains("max-width: 100%\""))
    }

    @Test func massstabIstDieFolie() {
        let html = Diagramme.bereite(balken)
        #expect(html.contains("viewBox=\"0 0 1728 "))
    }

    @Test func mehrereReihenBeiBalkenHabenEineLegende() {
        let html = Diagramme.bereite(zweiReihen)
        #expect(html.contains(#"class="legende""#))
    }

    @Test func donutMitDirekterBeschriftung() {
        let html = Diagramme.bereite(donut)
        #expect(anzahl(#"class="segment""#, in: html) == 3)
        #expect(html.contains("Alpha 50 %"))
        #expect(html.contains("Beta 25 %"))
    }

    @Test func englischeZahlenformate() {
        let html = Diagramme.bereite(balken.replacingOccurrences(of: "<td>30</td>", with: "<td>1,234.5</td>"), sprache: "en")
        #expect(html.contains(">1,234.5</text>"))
        let de = Diagramme.bereite(balken.replacingOccurrences(of: "<td>30</td>", with: "<td>1.234,5</td>"), sprache: "de")
        #expect(de.contains(">1.234,5</text>"))
    }

    @Test func andereTabellenBleibenUnveraendert() {
        let normal = "<table><tr><th>A</th></tr><tr><td>1</td></tr></table>"
        #expect(Diagramme.bereite(normal) == normal)
        let kaputt = #"<table class="chart-bar"><tr><td></td><th scope="col">A</th></tr><tr><th scope="row">x</th><td>viel</td></tr></table>"#
        #expect(Diagramme.bereite(kaputt) == kaputt)
    }

    @Test func imGeruestUndInDerTextfassung() {
        let slide = Slide(id: "a", html: "<h2>Zahlen</h2>\n" + balken)
        #expect(FolienGeruest.inhalt(fuer: slide, schritt: nil, sprache: "de").contains("<svg"))
        let text = Textfassung.html(fuer: Deck(sprache: "de", slides: [slide]), mitNotizen: false)
        #expect(!text.contains("<svg"))
        #expect(text.contains("<td>62</td>"))
        #expect(!text.contains("visually-hidden"))
    }

    @Test func stylesheetKenntDieDiagramme() {
        let stil = FolienGeruest.folienStil
        for muster in [".chart", ".chart svg", ".chart :is(.bar, .segment, .legende)", ".chart .nulllinie"] { #expect(stil.contains(muster), "\(muster)") }
    }

    // MARK: Regel „Diagramme“

    @Test func quelleOhneBefunde() {
        for quelle in [balken, zweiReihen, donut] {
            #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2>\n" + quelle)).isEmpty)
        }
    }

    @Test func hinweisWennNichtGezeichnetWerdenKann() {
        func hinweise(_ html: String) -> [Befund] {
            Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2>\n" + html)).filter { $0.regel == .diagramme }
        }
        let keineZahl = balken.replacingOccurrences(of: "<td>30</td>", with: "<td>viel</td>")
        #expect(hinweise(keineZahl).map(\.stufe) == [.zuPruefen])
        let negativ = donut.replacingOccurrences(of: "<td>25</td>", with: "<td>-25</td>")
        #expect(hinweise(negativ).count == 1)
        let viele = "<table class=\"chart-donut\"><caption>x</caption><tr><td></td><th scope=\"col\">W</th></tr>"
            + (1...8).map { "<tr><th scope=\"row\">K\($0)</th><td>\($0)</td></tr>" }.joined() + "</table>"
        #expect(hinweise(viele).count == 1)
        #expect(hinweise(balken).isEmpty)
    }

    @Test func tabelleOhneUeberschriftIstEinVerstoss() {
        let ohneKopf = #"<table class="chart-bar"><caption>x</caption><tr><td>a</td><td>1</td></tr></table>"#
        let befunde = Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2>" + ohneKopf))
        #expect(befunde.contains { $0.regel == .tabellen && $0.stufe == .verstoss })
    }

    // MARK: Galerie

    @Test func elementeInDerGalerie() {
        let neu: [FolienElement] = [.balkendiagramm, .donutdiagramm]
        #expect(neu.map(\.name) == ["Balkendiagramm", "Donutdiagramm"])
        for element in neu { #expect(element.gruppe == "Daten") }
        let de = Deck(sprache: "de", slides: [])
        let en = Deck(sprache: "en", slides: [])
        for element in neu {
            for deck in [de, en] {
                let html = "<h2>T</h2>\n" + element.html(in: deck)!
                #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: html)).isEmpty, "\(element.name) \(deck.sprache)")
                #expect(Diagramme.bereite(html, sprache: deck.sprache).contains("<svg"), "\(element.name)")
            }
        }
    }

    @Test func klassenImKatalogUndAgent() {
        let namen = Klassen.katalog.map(\.name)
        for klasse in ["chart-bar", "chart-bar-horizontal", "chart-bar-stacked", "chart-donut"] {
            #expect(namen.contains(klasse), "\(klasse)")
            #expect(AgentKontext.systemPrompt.contains(klasse), "\(klasse)")
        }
    }

    // MARK: Donut: Beschriftung und Inhalt bündig

    private let donutLang = """
    <table class="chart-donut">
      <caption>Startseiten mit zu geringem Textkontrast</caption>
      <tr><td></td><th scope="col">Prozent</th></tr>
      <tr><th scope="row">Unter 4,5 : 1</th><td>81</td></tr>
      <tr><th scope="row">Bestanden</th><td>19</td></tr>
    </table>
    """

    /// Alle Wertbeschriftungen des Donuts: x, Ankerseite und die Breite, auf die der Text gesetzt ist.
    private func donutBeschriftungen(_ html: String) -> [(x: Double, ende: Bool, laenge: Double)] {
        html.components(separatedBy: "<text class=\"wert").dropFirst().compactMap { teil in
            let kopf = String(teil.prefix(while: { $0 != ">" }))
            guard let x = Double(kopf.components(separatedBy: "x=\"").dropFirst().first?.prefix(while: { $0 != "\"" }) ?? ""),
                  let laenge = Double(kopf.components(separatedBy: "textLength=\"").dropFirst().first?.prefix(while: { $0 != "\"" }) ?? "")
            else { return nil }
            return (x, kopf.contains("text-anchor=\"end\""), laenge)
        }
    }

    @Test func linkeBeschriftungSetztDenTextAufEineFesteBreite() {
        // Die Breite des Textes hängt an der Schrift; mit textLength steht sie fest, und die linke Kante stimmt immer.
        let html = Diagramme.bereite(donutLang)
        let beschriftungen = donutBeschriftungen(html)
        #expect(beschriftungen.count == 2)
        #expect(html.contains("lengthAdjust=\"spacing\""))
    }

    @Test func donutBeginntBuendigMitDerBeschriftung() {
        // Ganz links in der Zeichnung steht entweder der Ring oder eine Wertbeschriftung – genau am Rand, nie davor und nie mit Abstand.
        let html = Diagramme.bereite(donutLang)
        let links = donutBeschriftungen(html).filter(\.ende).map { $0.x - $0.laenge }
        #expect(!links.isEmpty)
        #expect(abs((links.min() ?? 99) - 2) < 0.6, "\(links)")
        // Der Titel steht bei x=0 und ist höchstens ein paar Pixel entfernt.
        #expect(html.contains(#"class="titel" x="0""#))
    }

    @Test func titelGibtNichtMehrBreiteAlsNoetig() {
        // Die Zeichnung ist so breit wie ihr Inhalt, damit push-center und push-right den Donut an den richtigen Rand setzen.
        let html = Diagramme.bereite(donutLang)
        let breite = Double(html.components(separatedBy: "viewBox=\"0 0 ").dropFirst().first?.prefix(while: { $0 != " " }) ?? "") ?? 0
        #expect(breite > 400 && breite < 900, "\(breite)")
    }
}
