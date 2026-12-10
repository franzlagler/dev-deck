import Foundation
import Testing
@testable import DevDeckCore

@Suite("Hintergrundbild")
struct HintergrundbildTests {
    private let bild = #"<img class="background" src="medien/welle.png" alt="">"#

    private func befunde(_ slide: Slide) -> [Befund] {
        Regelwerk.standard.pruefe(slide).filter { $0.regel == .hintergrund }
    }

    @Test func hintergrundHTMLAusDemMedium() {
        var deck = Deck(sprache: "de", slides: [])
        deck.fuegeMediumHinzu(dateiname: "welle.png", daten: Data([1]))
        deck.setzeTextalternative(Textalternative(text: "Wellen"), fuerMedium: "welle.png")
        // Immer dekorativ, auch wenn das Medium eine Textalternative hat.
        #expect(deck.hintergrundHTML(fuerMedium: "welle.png") == bild)
    }

    private func slide(_ html: String, _ hintergrund: Hintergrund?) -> Slide {
        Slide(id: "s", html: html, hintergrund: hintergrund)
    }

    @Test func aufTitelfolieUndSectionErlaubt() {
        #expect(befunde(slide(#"<div class="title-slide"><h2>T</h2></div>"#, .bild("welle.png"))).isEmpty)
        #expect(befunde(slide(#"<div class="section"><p>Teil 1</p><h2>S</h2></div>"#, .bild("welle.png"))).isEmpty)
    }

    @Test func auchAufGewoehnlichenFolien() {
        // Seit ADR 0015: Bild auf jeder Folienart, Kontrast über den Schleier.
        #expect(befunde(slide("<h2>Normale Folie</h2><p>Text</p>", .bild("welle.png"))).isEmpty)
    }

    @Test func imHTMLIstEsEinBefund() {
        let gefunden = befunde(slide(bild + #"<div class="section"><h2>S</h2></div>"#, nil))
        #expect(gefunden.count == 1)
        #expect(gefunden.first?.meldung.contains("Reiter „Hintergrund“") == true)
        #expect(gefunden.first?.meldung.contains("hintergrund_setzen") == true)
    }

    @Test func textfassungLaesstEsWeg() {
        let slide = Slide(id: "a", html: #"<div class="title-slide"><h2>Start</h2></div>"#, hintergrund: .bild("welle.png"))
        #expect(!Textfassung.html(fuer: Deck(sprache: "de", slides: [slide]), mitNotizen: false).contains("welle"))
    }

    @Test func grundstilLegtDasBildRandlosHinterDenInhalt() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains("section[aria-roledescription] > img.background {"))
        #expect(stil.contains("object-fit: cover"))
        #expect(stil.contains("section[aria-roledescription]:has(> img.background) { position: relative; }"))
        #expect(stil.contains("section[aria-roledescription] > img.background.contain { object-fit: contain; }"))
    }
}

@Suite("Text auf Hintergrundbild")
struct TextAufHintergrundbildTests {
    private func css(_ werte: [String: String] = [:], farben: [String: String] = [:]) -> String {
        Gestaltung.css(fuer: Theme(name: "T", werte: farben, gestaltung: werte))
    }

    @Test func schleierMitBerechneterDeckkraft() {
        // Abgeschwächt ist der Standard (ADR 0029): Schleier in der Fläche der Vorlage, nur ohne data-image-plain.
        let theme = Theme(name: "T")
        let deckkraft = Gestaltung.schleierDeckkraft(fuer: theme, flaeche: "accent")
        let stil = Gestaltung.css(fuer: theme)
        #expect(stil.contains("section[aria-roledescription]:has(> img.background) > .section { background: transparent; }"))
        #expect(stil.contains("section[aria-roledescription]:has(> img.background):not([data-image-plain]) > .section::before { content: \"\"; position: absolute; inset: 0; background: var(--color-accent); opacity: \(deckkraft);"))
        #expect(stil.contains("section[aria-roledescription]:has(> img.background) > .section > * { position: relative; }"))
    }

    /// Mischt die Flächenfarbe mit Deckkraft über Weiß bzw. Schwarz – wie der Browser in sRGB.
    private func mischung(_ flaeche: Farbe, _ deckkraft: Double, ueber bild: Int) -> Farbe {
        func k(_ f: Int) -> Int { Int((deckkraft * Double(f) + (1 - deckkraft) * Double(bild)).rounded()) }
        return Farbe(rot: k(flaeche.rot), gruen: k(flaeche.gruen), blau: k(flaeche.blau))
    }

    @Test(arguments: ["accent", "background", "surface"])
    func schleierHaeltDenKontrastImSchlimmstenFall(_ flaeche: String) {
        let theme = Theme.standard
        let deckkraft = Gestaltung.schleierDeckkraft(fuer: theme, flaeche: flaeche)
        #expect(Double(deckkraft)! > 0 && Double(deckkraft)! <= 1)
        let f = Gestaltung.Flaeche(flaeche)
        let grund = Farbe(css: theme.wert(f.hintergrund))!
        for bild in [0, 255] {
            let unten = mischung(grund, Double(deckkraft)!, ueber: bild)
            #expect(Farbe(css: theme.wert(f.text))!.kontrast(zu: unten) >= 4.5, "\(flaeche) Text über \(bild)")
            #expect(Farbe(css: theme.wert(f.nebentext))!.kontrast(zu: unten) >= 4.5, "\(flaeche) Nebentext über \(bild)")
            #expect(Farbe(css: theme.wert(f.ueberschrift))!.kontrast(zu: unten) >= 3, "\(flaeche) Überschrift über \(bild)")
        }
    }

    @Test func schleierNichtStaerkerAlsNoetig() {
        // Weiß auf dem Standard-Akzent schafft 4,5 : 1 deutlich vor voller Deckung.
        #expect(Double(Gestaltung.schleierDeckkraft(fuer: .standard, flaeche: "accent"))! < 0.9)
    }

    @Test func dachzeileInAkzentAufSchleierWirdGeprueft() {
        let theme = Theme(name: "T", gestaltung: ["section-background": "background", "section-kicker-color": "accent"])
        let deckkraft = Double(Gestaltung.schleierDeckkraft(fuer: theme, flaeche: "background"))!
        let grund = Farbe(css: theme.wert("color-background"))!
        for bild in [0, 255] {
            #expect(Farbe(css: theme.wert("color-accent"))!.kontrast(zu: mischung(grund, deckkraft, ueber: bild)) >= 4.5)
        }
    }

    @Test func weiterhinNurTokens() {
        for werte in [["title-image-soften": "off"], ["section-image-soften": "on"], [:]] {
            let stil = css(werte)
            #expect(TokenFarbenRegel.farbliterale(inCSS: stil).isEmpty)
            #expect(!stil.contains("transform"))
        }
    }

    @Test func musterfolieMitBeispielbild() {
        for bereich in ["Titelfolie", "Section"] {
            let slide = GestaltungsSchema.musterfolie(fuer: bereich, mitHintergrundbild: true)
            #expect(slide.hintergrund?.art == .bild, "\(bereich)")
            #expect(!slide.html.contains("background"), "\(bereich)")
            let deck = Deck(sprache: "de", slides: [slide])
            #expect(FolienGeruest.dokument(fuer: slide, in: deck).contains(#"<img class="background" src="data:image/svg+xml"#), "\(bereich)")
            #expect(Regelwerk.standard.pruefe(slide).isEmpty, "\(bereich)")
            #expect(Regelwerk.standard.pruefe(deck).isEmpty, "\(bereich)")
            #expect(Verweispruefung.pruefe(deck).isEmpty, "\(bereich)")
        }
    }

    @Test func agentKenntDenHintergrund() {
        #expect(AgentKontext.systemPrompt.contains("hintergrund_setzen"))
        #expect(!AgentKontext.systemPrompt.contains(#"class="background""#))
    }
}

@Suite("Hintergrundbild setzen")
struct HintergrundSetzenTests {
    private func deck(_ html: String) -> Deck {
        var d = Deck(sprache: "de", slides: [Slide(id: "s", html: html)])
        d.fuegeMediumHinzu(dateiname: "welle.png", daten: Data([1]))
        d.fuegeMediumHinzu(dateiname: "berg.jpg", daten: Data([2]))
        return d
    }

    @Test func setzenLaesstDasHTMLUnberuehrt() {
        var d = deck("<h2>S</h2>")
        d.setzeFolienart(.section, fuer: "s")
        d.setzeHintergrund(.bild("welle.png"), fuer: "s")
        #expect(d.slides[0].html == "<h2>S</h2>")
        #expect(d.slides[0].hintergrundMedium == "welle.png")
        #expect(Regelwerk.standard.pruefe(d).isEmpty)
    }

    @Test func ersetzenUndEntfernen() {
        var d = deck(#"<div class="section"><h2>S</h2></div>"#)
        d.setzeHintergrund(.bild("welle.png"), fuer: "s")
        d.setzeHintergrund(.bild("berg.jpg", darstellung: .einpassen), fuer: "s")
        #expect(d.slides[0].hintergrund == .bild("berg.jpg", darstellung: .einpassen))
        d.setzeHintergrund(nil, fuer: "s")
        #expect(d.slides[0].hintergrund == nil)
        #expect(d.slides[0].hintergrundMedium == nil)
    }

    @Test func geruestSetztDasBildGanzNachVorne() {
        var d = deck(#"<div class="title-slide"><h2>T</h2></div>"#)
        d.setzeHintergrund(.bild("welle.png"), fuer: "s")
        let html = FolienGeruest.dokument(fuer: d.slides[0], in: d)
        #expect(html.contains("<img class=\"background\" src=\"medien/welle.png\" alt=\"\">\n<div class=\"title-slide\">"))
        d.setzeHintergrund(.bild("welle.png", darstellung: .einpassen), fuer: "s")
        #expect(FolienGeruest.dokument(fuer: d.slides[0], in: d).contains(#"<img class="background contain" src="medien/welle.png" alt="">"#))
    }

    @Test func zaehltAlsVerwendungUndVerweis() {
        var d = deck(#"<div class="title-slide"><h2>T</h2></div>"#)
        d.setzeHintergrund(.bild("welle.png"), fuer: "s")
        #expect(d.verwendungen(vonMedium: "welle.png") == ["s"])
        d.loescheMedium("welle.png")
        #expect(Verweispruefung.pruefe(d).map(\.verweis) == ["medien/welle.png"])
    }
}
