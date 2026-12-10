import Foundation
import Testing
@testable import DevDeckCore

@Suite("Typo-Skala")
struct TypoSkalaTests {
    @Test func verhaeltnisNurAusDerAuswahl() {
        let skala = TokenSchema.token("size-scale")!
        #expect(skala.art == .verhaeltnis)
        #expect(skala.standardwert == "1.333")
        for gueltig in ["1.2", "1.25", "1.333", "1.5"] { #expect(skala.pruefe(gueltig) == nil, "\(gueltig)") }
        for ungueltig in ["1.3", "2", "1", "x", ""] { #expect(skala.pruefe(ungueltig) != nil, "\(ungueltig)") }
        // Nach der Wirkung benannt, nicht nach musikalischen Intervallen (ADR 0018).
        #expect(TypoSkala.verhaeltnisse.map(\.name) == ["Dezent", "Ausgewogen", "Deutlich", "Kräftig"])
    }

    @Test func stufenInTShirtGroessen() {
        #expect(Groessenstufe.allCases.map(\.rawValue) == ["sm", "md", "lg", "xl", "2xl", "3xl", "4xl"])
        #expect(Groessenstufe.allCases.allSatisfy { $0.rawValue.count >= 2 })
        #expect(Groessenstufe.xxl.token == "--size-2xl")
        #expect(Groessenstufe.xxl.klasse == "size-2xl")
    }

    @Test func stufenDesStandards() {
        let t = Theme.standard
        #expect(Groessenstufe.allCases.map { Int(t.groesse($0).rounded()) } == [30, 40, 53, 71, 95, 126, 169])
    }

    @Test func allesWaechstMitDerGrundgroesse() {
        let t = Theme(name: "T", werte: ["size-base": "32px", "size-scale": "1.25"])
        #expect(t.groesse(.md) == 32)
        #expect(t.groesse(.lg) == 40)
        #expect(t.groesse(.xl) == 50)
        #expect(t.groesse(.xxl) == 62.5)
        #expect(t.groesse(.sm) == 25.6)
    }

    @Test func keineStufeUnter24px() {
        let t = Theme(name: "T", werte: ["size-base": "24px", "size-scale": "1.5"])
        #expect(t.groesse(.sm) == 24)
        #expect(t.groesse(.md) == 24)
    }

    @Test func cssNenntNurStufen() {
        let css = Theme(name: "T", werte: ["size-base": "32px", "size-scale": "1.25"]).css
        #expect(css.contains("--size-base: 32px;"))
        #expect(css.contains("--size-scale: 1.25;"))
        #expect(css.contains("--size-sm: 25.6px;"))
        #expect(css.contains("--size-md: 32px;"))
        #expect(css.contains("--size-lg: 40px;"))
        #expect(css.contains("--size-xl: 50px;"))
        #expect(css.contains("--size-2xl: 62.5px;"))
        #expect(css.contains("--size-3xl: 78.1px;"))
        #expect(css.contains("--size-4xl: 97.7px;"))
        // Keine Größe gehört zu einem Element (ADR 0018).
        for alt in ["--size-text", "--size-h1", "--size-h2", "--size-h3"] { #expect(!css.contains(alt), "\(alt)") }
    }

    @Test func alteEinzelgroessenWerdenUmgerechnet() throws {
        // Standard von früher: Text 40, Folientitel 88 → (88/40)^(1/3) ≈ 1,30 → nächstes Verhältnis 1,333.
        let json = #"{"name":"Alt","kennung":"k","werte":{"size-text":"36px","size-h1":"80px","size-h2":"56px","size-h3":"44px"}}"#
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.werte["size-base"] == "36px")
        #expect(theme.werte["size-scale"] == "1.333")
        for alt in ["size-text", "size-h1", "size-h2", "size-h3"] { #expect(theme.werte[alt] == nil, "\(alt)") }
    }

    @Test func umrechnungWaehltDasNaechsteVerhaeltnis() {
        #expect(TypoSkala.naechstesVerhaeltnis(text: 40, h1: 78) == "1.25")
        #expect(TypoSkala.naechstesVerhaeltnis(text: 40, h1: 69) == "1.2")
        #expect(TypoSkala.naechstesVerhaeltnis(text: 30, h1: 101) == "1.5")
    }

    @Test func nurTextgroesseOhneTitelBehaeltDenStandard() throws {
        let json = #"{"name":"Alt","kennung":"k","werte":{"size-text":"44px"}}"#
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.werte["size-base"] == "44px")
        // Früherer Standardtitel 88px zu 44px → 2^(1/3) ≈ 1,26 → 1,25.
        #expect(theme.werte["size-scale"] == "1.25")
    }

    @Test func agentSiehtDieAbgeleitetenGroessen() {
        var deck = Deck(sprache: "de", slides: [])
        var w = AgentWerkzeuge()
        let ergebnis = w.fuehreAus(name: "theme_lesen", eingabe: [:], deck: &deck)
        // Slides gestalten über Klassen (ADR 0019): der Agent sieht die Größenklassen mit ihren Pixelwerten.
        let groessen = ergebnis.inhalt["groessenklassen"]
        #expect(groessen?["size-2xl"]?.text == "94.8px")
        #expect(groessen?["size-md"]?.text == "40px")
        #expect(ergebnis.inhalt["schriftgroessen"] == nil)
        #expect(ergebnis.inhalt["tokens"]?.liste?.first?["verwendung"] == nil)
    }
}

@Suite("Mitwachsen mit dem Titel")
struct MitwachsenTests {
    private func css(_ werte: [String: String] = [:]) -> String {
        Gestaltung.css(fuer: Theme(name: "T", gestaltung: werte))
    }

    @Test func untertitelDerTitelfolieWaechstMit() {
        // Standard 3xl → Untertitel md (eine Spur kleiner als zuvor); jede Stufe mehr beim Titel hebt ihn um eine Stufe, nie unter md.
        #expect(css().contains(".title-slide hgroup > p { font-size: var(--size-md); }"))
        #expect(css(["title-size": "4xl"]).contains(".title-slide hgroup > p { font-size: var(--size-lg); }"))
        #expect(css(["title-size": "2xl"]).contains(".title-slide hgroup > p { font-size: var(--size-md); }"))
    }

    @Test func titelUndUntertitelHabenKeinenZusaetzlichenAbstand() {
        #expect(FolienGeruest.folienStil.contains("hgroup > h2 { margin-bottom: 0; }"))
    }

    @Test func dachzeileWaechstMitDemSectionTitel() {
        #expect(css(["section-size": "4xl"]).contains(".section > p:first-child, .section > .box > p:first-child { font-size: var(--size-xl); }"))
    }

    @Test func untertitelGewoehnlicherFolienWaechstMitDemFolientitel() {
        #expect(css().contains("section[aria-roledescription] > hgroup > p { font-size: var(--size-md); }"))
        // Auch mit einem gespeicherten Wert gilt die feste Größe (ADR 0047).
        #expect(css(["content-title-size": "3xl"]).contains("section[aria-roledescription] > hgroup > p { font-size: var(--size-md); }"))
    }

    @Test func verschachtelteListenSindImmerKleiner() {
        // Fest vorgegeben (ADR 0047): je Ebene eine Stufe kleiner, auch wenn ein älteres Theme „gleich groß“ gespeichert hat.
        for werte in [[:], ["nested-lists": "same"]] {
            #expect(css(werte).contains("li > ul, li > ol { font-size: max(24px, calc(1em / var(--size-scale))); }"))
        }
        #expect(GestaltungsSchema.option("nested-lists")?.festgelegt == true)
    }
}

@Suite("Titelgrößen als Größenstufen")
struct TitelgroessenTests {
    private func css(_ werte: [String: String] = [:]) -> String {
        Gestaltung.css(fuer: Theme(name: "T", gestaltung: werte))
    }

    @Test func titelgroessenSindStufen() {
        for name in ["title-size", "content-title-size", "section-size", "statement-size"] {
            #expect(GestaltungsSchema.option(name)?.auswahl.map(\.wert) == ["2xl", "3xl", "4xl"], "\(name)")
        }
        #expect(GestaltungsSchema.option("content-title-size")?.standardwert == "2xl")
        #expect(GestaltungsSchema.option("statement-size")?.standardwert == "3xl")
    }

    @Test func titelLiegenAufDerSkala() {
        #expect(css().contains(".statement h2 { color: var(--color-heading); font-size: var(--size-3xl); }"))
        #expect(css(["statement-size": "4xl"]).contains(".statement h2 { color: var(--color-heading); font-size: var(--size-4xl); }"))
        #expect(css().contains("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup > h2 { font-size: var(--size-2xl); }"))
    }

    @Test func fruehereTitelgroessenWerdenUebernommen() throws {
        let json = #"{"name":"Alt","kennung":"k","gestaltung":{"title-size":"m","statement-size":"l","section-size":"xl","content-title-size":"l","title-align":"start"}}"#
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.gestaltungswerte["title-size"] == "2xl")
        #expect(theme.gestaltungswerte["statement-size"] == "3xl")
        #expect(theme.gestaltungswerte["section-size"] == "4xl")
        #expect(theme.gestaltungswerte["content-title-size"] == "3xl")
        #expect(theme.gestaltungswerte["title-align"] == "start")
    }
}

@Suite("Größenklassen")
struct GroessenklassenTests {
    @Test func jedeStufeIstEineKlasse() {
        let stil = FolienGeruest.folienStil
        for stufe in Groessenstufe.allCases {
            #expect(stil.contains(".\(stufe.klasse) { font-size: var(\(stufe.token)) !important;"), "\(stufe.rawValue)")
        }
        // Große Stufen bekommen die Zeilenhöhe der Überschriften, kleine die des Fließtexts.
        #expect(stil.contains(".size-md { font-size: var(--size-md) !important; line-height: var(--line-height-text) !important; }"))
        #expect(stil.contains(".size-2xl { font-size: var(--size-2xl) !important; line-height: var(--line-height-heading) !important; }"))
    }

    @Test func elementeBekommenStufenImGeruest() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains("font-size: var(--size-md);"))
        #expect(stil.contains("h2 { font-size: var(--size-2xl); }"))
        #expect(stil.contains("h3 { font-size: var(--size-xl); }"))
        #expect(stil.contains("h4 { font-size: var(--size-lg); }"))
        for alt in ["--size-text", "--size-h1", "--size-h2", "--size-h3"] { #expect(!stil.contains(alt), "\(alt)") }
    }

    @Test func fruehereGroessenInSlidesWerdenUmbenannt() {
        let alt = #"<p style="font-size: var(--size-h2)">A</p><style>.x { font-size: var(--size-h1); } .y { font-size: var(--size-text); }</style><h4 style="font-size:var(--size-h3)">B</h4>"#
        #expect(Klassen.migriert(alt) == #"<p style="font-size: var(--size-xl)">A</p><style>.x { font-size: var(--size-2xl); } .y { font-size: var(--size-md); }</style><h4 style="font-size:var(--size-lg)">B</h4>"#)
        // In Text und Code bleibt alles, wie es ist.
        let code = "<pre><code class=\"language-css\">h1 { font-size: var(--size-h1); }</code></pre>"
        #expect(Klassen.migriert(code) == code)
    }

    @Test func agentKenntDieStufen() {
        let prompt = AgentKontext.systemPrompt
        #expect(prompt.contains(#"class="size-2xl""#))
        #expect(!prompt.contains("size-h1"))
        // Tokens sind intern (ADR 0019): Die Vorgaben nennen keine var(--…) für Slides.
        #expect(!prompt.contains("var(--"))
    }
}
