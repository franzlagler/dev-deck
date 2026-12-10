import Testing
@testable import DevDeckCore

/// Prüft eine Slide mit gültigem Folientitel plus `inhalt` und liefert die Regeln der Befunde.
private func regeln(_ inhalt: String) -> [RegelID] {
    let slide = Slide(id: "s", html: "<h2>Titel</h2>\n" + inhalt)
    // Der Absatz-Hinweis gehört nicht zu dem, was diese Tests prüfen: Sie setzen Elemente ohne <p> ein.
    return Regelwerk.standard.pruefe(slide).map(\.regel).filter { $0 != .absaetze && $0 != .tabellenNamen }
}

@Suite("Regel „Überschriftenebenen“ – Überschriften überspringen keine Ebene")
struct UeberschriftenRegelTests {
    @Test func lueckenloseHierarchieIstOk() {
        #expect(regeln("<h3>A</h3><h4>B</h4><h3>C</h3>").isEmpty)
    }

    @Test func zurueckspringenIstOk() {
        #expect(regeln("<h3>A</h3><h4>B</h4><h5>C</h5><h3>D</h3>").isEmpty)
    }

    @Test func h1AufH3IstBefund() {
        #expect(regeln("<h4>Zu tief</h4>") == [.ueberschriften])
    }

    @Test func h2AufH4IstBefund() {
        #expect(regeln("<h3>A</h3><h5>B</h5>") == [.ueberschriften])
    }

    @Test func mehrereSpruengeErgebenEinenBefund() {
        #expect(regeln("<h4>A</h4><h6>B</h6>") == [.ueberschriften])
    }
}

@Suite("Regel „Textalternativen“ – Bilder haben eine Textalternative")
struct TextalternativeRegelTests {
    @Test func bildMitAltTextIstOk() {
        #expect(regeln(#"<img src="a.png" alt="Architekturübersicht">"#).isEmpty)
    }

    @Test func bildOhneAltIstBefund() {
        #expect(regeln(#"<img src="a.png">"#) == [.textalternative])
    }

    @Test func leererAltIstDekorativ() {
        // alt="" ist nach HTML bereits dekorativ (implizite Rolle „presentation“); kein role nötig.
        #expect(regeln(#"<img src="a.png" alt="">"#).isEmpty)
        #expect(regeln(#"<img src="a.png" alt="" role="presentation">"#).isEmpty)
        #expect(regeln(#"<img src="a.png" alt="" role="none">"#).isEmpty)
        #expect(regeln(#"<img src="a.png" alt="" aria-hidden="true">"#).isEmpty)
    }

    @Test func altAusLeerzeichenZaehltAlsLeer() {
        #expect(regeln(#"<img src="a.png" alt="   ">"#) == [.textalternative])
    }

    @Test func svgMitTitelOderLabelIstOk() {
        #expect(regeln(#"<svg role="img"><title>Logo</title></svg>"#).isEmpty)
        #expect(regeln(#"<svg role="img" aria-label="Logo"></svg>"#).isEmpty)
        #expect(regeln(#"<svg aria-hidden="true"></svg>"#).isEmpty)
    }

    @Test func svgOhneTextalternativeIstBefund() {
        #expect(regeln(#"<svg><circle r="4"></circle></svg>"#) == [.textalternative])
    }

    @Test func jedesFehlendeBildEinBefund() {
        #expect(regeln(#"<img src="a.png"><img src="b.png">"#) == [.textalternative, .textalternative])
    }
}

@Suite("Regel „Sprache“ – Sprache")
struct SpracheRegelTests {
    @Test func deckMitGueltigerSpracheIstOk() {
        for sprache in ["de", "en", "de-AT", "zh-Hant-TW"] {
            let deck = Deck(sprache: sprache, slides: [])
            #expect(Regelwerk.standard.pruefe(deck).isEmpty, "\(sprache)")
        }
    }

    @Test func deckOhneSpracheIstDeckBefund() {
        let deck = Deck(sprache: "  ", slides: [])
        let befunde = Regelwerk.standard.pruefe(deck)
        #expect(befunde.map(\.regel) == [.sprache])
        #expect(befunde.first?.slideID == nil)
    }

    @Test func deckMitUngueltigerSpracheIstDeckBefund() {
        let deck = Deck(sprache: "Deutsch", slides: [])
        #expect(Regelwerk.standard.pruefe(deck).map(\.regel) == [.sprache])
    }

    @Test func sprachwechselInSlideMussGueltigSein() {
        #expect(regeln(#"<p lang="en">Hello</p>"#).isEmpty)
        #expect(regeln(#"<p lang="englisch">Hello</p>"#) == [.sprache])
        #expect(regeln(#"<p lang="">Hello</p>"#) == [.sprache])
    }
}

@Suite("Regel „Linktexte“ – sprechende Links")
struct LinkRegelTests {
    @Test func sprechenderLinkIstOk() {
        #expect(regeln(#"<a href="https://x.dev">Swift-Dokumentation zu Concurrency</a>"#).isEmpty)
    }

    @Test func generischerLinktextIstBefund() {
        for text in ["hier", "Hier", "klick hier", "mehr", "Link", "click here", "read more", "Mehr erfahren"] {
            #expect(regeln(#"<a href="https://x.dev">\#(text)</a>"#) == [.links], "\(text)")
        }
    }

    @Test func nackteURLIstBefund() {
        #expect(regeln(#"<a href="https://x.dev/a">https://x.dev/a</a>"#) == [.links])
        #expect(regeln(#"<a href="https://x.dev">www.x.dev</a>"#) == [.links])
    }

    @Test func leererLinkIstBefund() {
        #expect(regeln(#"<a href="https://x.dev"></a>"#) == [.links])
    }

    @Test func ariaLabelUndBildAltZaehlenAlsText() {
        #expect(regeln(#"<a href="https://x.dev" aria-label="Projekt auf GitHub">hier</a>"#).isEmpty)
        #expect(regeln(#"<a href="https://x.dev"><img src="g.png" alt="Projekt auf GitHub"></a>"#).isEmpty)
    }

    @Test func ankerOhneHrefIstKeinLink() {
        #expect(regeln(#"<a id="sprungziel"></a>"#).isEmpty)
    }
}

@Suite("Regel „Tabellenköpfe“ – Tabellen haben Kopfzellen")
struct TabellenRegelTests {
    @Test func tabelleMitKopfzellenIstOk() {
        #expect(regeln("<table><tr><th>Name</th></tr><tr><td>A</td></tr></table>").isEmpty)
    }

    @Test func tabelleOhneKopfzellenIstBefund() {
        #expect(regeln("<table><tr><td>A</td></tr></table>") == [.tabellen])
    }

    @Test func layoutTabelleIstAusgenommen() {
        #expect(regeln(#"<table role="presentation"><tr><td>A</td></tr></table>"#).isEmpty)
    }
}

@Suite("Regel „Tabellen mit Namen“ – Hinweis ohne Beschriftung")
struct TabellenNamenRegelTests {
    private func befunde(_ html: String) -> [Befund] {
        Regelwerk.standard.pruefe(Slide(id: "t", html: html)).filter { $0.regel == .tabellenNamen }
    }

    @Test func tabelleOhneNamenIstHinweis() {
        let b = befunde("<table><tr><th>A</th></tr></table>")
        #expect(b.count == 1)
        #expect(b.first?.stufe == .zuPruefen)
    }

    @Test func captionOderAriaGibtEinenNamen() {
        #expect(befunde("<table><caption>Umsatz</caption><tr><th>A</th></tr></table>").isEmpty)
        #expect(befunde(#"<table aria-label="Umsatz"><tr><th>A</th></tr></table>"#).isEmpty)
        #expect(befunde(#"<table aria-labelledby="t"><tr><th>A</th></tr></table>"#).isEmpty)
    }

    @Test func leereCaptionZaehltNicht() {
        #expect(befunde("<table><caption> </caption><tr><th>A</th></tr></table>").count == 1)
        #expect(befunde(#"<table aria-label=" "><tr><th>A</th></tr></table>"#).count == 1)
    }

    @Test func dekorativeTabelleIstAusgenommen() {
        #expect(befunde(#"<table role="presentation"><tr><td>A</td></tr></table>"#).isEmpty)
    }

    @Test func diagrammHatEineEigeneMeldung() {
        let normal = befunde("<table><tr><th>A</th></tr></table>")
        let chart = befunde(#"<table class="chart-bar"><tr><th>A</th></tr></table>"#)
        #expect(chart.count == 1)
        #expect(chart.first?.meldung != normal.first?.meldung)
    }
}

@Suite("Regel „Bewegung“ – reduzierte Bewegung")
struct BewegungRegelTests {
    @Test func slideOhneAnimationIstOk() {
        #expect(regeln("<style>p { color: inherit; }</style><p>x</p>").isEmpty)
    }

    @Test func keinFolientitelIstVerstossMehrereSindEinHinweis() {
        func stufen(_ html: String) -> [Befund.Stufe] {
            Regelwerk.standard.pruefe(Slide(id: "s", html: html)).filter { $0.regel == .folientitel }.map(\.stufe)
        }
        #expect(stufen("<p>Nur Text</p>") == [.verstoss])
        #expect(stufen("<h2></h2><p>x</p>") == [.verstoss])
        #expect(stufen("<h2>Eins</h2><h2>Zwei</h2>") == [.zuPruefen])
        #expect(stufen("<h2>Eins</h2>").isEmpty)
    }

    @Test func animationOhneReducedMotionIstBefund() {
        #expect(regeln("<style>p { animation: puls 1s infinite; }</style><p>x</p>") == [.bewegung])
        #expect(regeln("<style>p { transition: opacity 1s; }</style><p>x</p>") == [.bewegung])
    }

    @Test func bewegungIstImmerNurEinHinweis() {
        // ADR 0040: Im Vortrag kann das Publikum Bewegung nicht abschalten; prefers-reduced-motion schützt nur den Export.
        let b = Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2><style>p { animation: puls 1s; }</style><p>x</p>"))
        #expect(b.map(\.stufe) == [.zuPruefen])
        #expect(b[0].meldung.contains("5 Sekunden"))
    }

    @Test func animationMitReducedMotionIstTrotzdemEinHinweis() {
        let css = """
        <style>
        p { animation: puls 1s infinite; }
        @media (prefers-reduced-motion: reduce) { p { animation: none; } }
        </style><p>x</p>
        """
        #expect(regeln(css) == [.bewegung])
    }

    @Test func animationImStyleAttributIstEinHinweis() {
        // Inline-Styles lassen sich nicht per Media Query abschalten.
        #expect(regeln(#"<p style="animation: puls 1s">x</p>"#) == [.bewegung])
        let stufe = Regelwerk.standard.pruefe(Slide(id: "s", html: #"<h2>T</h2><p style="animation: puls 1s">x</p>"#)).first?.stufe
        #expect(stufe == .zuPruefen)
    }

    @Test func marqueeIstBefund() {
        #expect(regeln("<marquee>Laufschrift</marquee>") == [.bewegung])
    }
}
