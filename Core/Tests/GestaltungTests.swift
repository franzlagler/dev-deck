import Foundation
import Testing
@testable import DevDeckCore

@Suite("Design scheme")
struct GestaltungsSchemaTests {
    @Test func namenSindEindeutigUndStandardwerteGueltig() {
        let namen = GestaltungsSchema.optionen.map(\.name)
        #expect(Set(namen).count == namen.count)
        for option in GestaltungsSchema.optionen where option.maxZeichen == nil {
            #expect(option.auswahl.contains { $0.wert == option.standardwert }, "\(option.name)")
            #expect(option.auswahl.count >= 2, "\(option.name)")
        }
        // Free characters remain the exception: only the agenda's bullet.
        #expect(GestaltungsSchema.optionen.filter { $0.maxZeichen != nil }.map(\.name) == ["agenda-marker"])
    }

    @Test func bereicheInFesterReihenfolge() {
        #expect(GestaltungsSchema.bereiche == ["Titelfolie", "Titel + Inhalt", "Zwei Spalten", "Section", "Statement", "Agenda", "Diagramme"])
        for bereich in GestaltungsSchema.bereiche {
            #expect(!GestaltungsSchema.optionen(im: bereich).isEmpty, "\(bereich)")
        }
    }
}

@Suite("Design in the Theme")
struct GestaltungImThemeTests {
    @Test func fehlendeOderUngueltigeWerteNutzenDenStandard() {
        let theme = Theme(name: "T", gestaltung: ["section-background": "pink", "title-align": "start"])
        // Background: the default is color – for Section the accent, for the title slide the background color (ADR 0012).
        #expect(theme.gestaltung("section-background") == "color")
        #expect(theme.eigenerHintergrund("section-background") == .farbe("var(--color-accent)"))
        #expect(theme.gestaltung("title-align") == "start")
        #expect(theme.eigenerHintergrund("title-background") == .farbe("var(--color-background)"))
    }

    @Test func wirdGespeichertUndGelesen() throws {
        let theme = Theme(name: "T", gestaltung: ["agenda-numbers": "leading-zero"])
        let gelesen = try JSONDecoder().decode(Theme.self, from: JSONEncoder().encode(theme))
        #expect(gelesen == theme)
        #expect(gelesen.gestaltung("agenda-numbers") == "leading-zero")
    }

    @Test func altesThemeOhneGestaltung() throws {
        let json = ##"{"name":"Alt","kennung":"k","version":3,"werte":{"color-text":"#111111"}}"##
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.gestaltungswerte.isEmpty)
    }

    @Test func duplizierenUebernimmtDieGestaltung() throws {
        var bibliothek = ThemeBibliothek()
        let original = bibliothek.neu(name: "A")
        var bearbeitet = original
        bearbeitet.gestaltungswerte["title-align"] = "start"
        try bibliothek.speichere(bearbeitet)
        let kopie = try bibliothek.dupliziere(original.kennung, name: "B")
        #expect(kopie.gestaltung("title-align") == "start")
    }
}

@Suite("Design as CSS")
struct GestaltungCSSTests {
    private func css(_ werte: [String: String] = [:]) -> String {
        Gestaltung.css(fuer: Theme(name: "T", gestaltung: werte))
    }

    @Test func schriftstaerkeVonTitelfolieUndSection() {
        for praefix in ["title", "section"] {
            let option = GestaltungsSchema.option("\(praefix)-weight")
            #expect(option?.auswahl.map(\.wert) == ["theme", "400", "500", "600", "700", "800"])
            #expect(option?.standardwert == "theme")
        }
        // Default: the weight of the headings from the Theme, no own value in the CSS.
        #expect(!css([:]).contains(".title-slide h2 { font-weight"))
        #expect(css(["title-weight": "400"]).contains(".title-slide h2 { font-weight: 400; }"))
        #expect(css(["section-weight": "800"]).contains(".section h2 { font-weight: 800; }"))
        #expect(Theme(name: "T", gestaltung: ["title-weight": "900"]).gestaltung("title-weight") == "theme")
    }

    @Test func standardEntsprichtDemBisherigenAussehen() {
        let stil = css()
        #expect(stil.contains(".section { background: var(--color-accent); color: var(--color-on-accent);"))
        #expect(stil.contains(".title-slide { background: var(--color-background); color: var(--color-text); align-items: center; text-align: center; justify-content: center; }"))
        #expect(stil.contains(".section { background: var(--color-accent); color: var(--color-on-accent); align-items: flex-start; text-align: left; justify-content: center; }"))
    }

    @Test func titelfolieLinksUntenAufAkzent() {
        let stil = css(["title-background": "accent", "title-align": "start", "title-valign": "bottom"])
        #expect(stil.contains(".title-slide { background: var(--color-accent); color: var(--color-on-accent); align-items: flex-start; text-align: left; justify-content: flex-end; }"))
        #expect(stil.contains(".title-slide h2 { color: var(--color-on-accent);"))
    }

    @Test func titelgroesse() {
        #expect(css(["statement-size": "4xl"]).contains(".statement h2 { color: var(--color-heading); font-size: var(--size-4xl); }"))
    }

    @Test func dachzeileFarbeUndSchriftGetrennt() {
        #expect(css().contains(".section > p:first-child, .section > .box > p:first-child { color: var(--color-on-accent); font-family: inherit; }"))
        #expect(css(["section-kicker-color": "accent", "section-kicker-font": "code", "section-background": "background"])
            .contains(".section > p:first-child, .section > .box > p:first-child { color: var(--color-accent); font-family: var(--font-code); }"))
        #expect(css(["section-kicker-color": "muted", "section-background": "surface"])
            .contains(".section > p:first-child, .section > .box > p:first-child { color: var(--color-text-muted);"))
        #expect(GestaltungsSchema.option("section-kicker-color")?.beschriftung == "Farbe der Dachzeile")
        #expect(GestaltungsSchema.option("section-kicker-font")?.beschriftung == "Schrift der Dachzeile")
    }

    @Test func alteDachzeilenOptionWirdUebernommen() throws {
        for (alt, farbe, schrift) in [("accent", "accent", "text"), ("code", "text", "code"), ("text", "text", "text")] {
            let json = #"{"name":"T","kennung":"k","werte":{},"gestaltung":{"section-kicker":"\#(alt)"}}"#
            let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
            #expect(theme.gestaltung("section-kicker-color") == farbe, "\(alt)")
            #expect(theme.gestaltung("section-kicker-font") == schrift, "\(alt)")
            #expect(theme.gestaltungswerte["section-kicker"] == nil)
        }
    }

    @Test func agendaNummern() {
        #expect(css().contains(#"content: counter(agenda) "." / """#))
        #expect(css(["agenda-numbers": "leading-zero"]).contains(#"content: counter(agenda, decimal-leading-zero) / """#))
        #expect(css(["agenda-numbers": "dash"]).contains(#"content: "–" / """#))
        let akzent = css(["agenda-number-color": "accent", "agenda-number-font": "code"])
        #expect(akzent.contains("color: var(--color-accent)"))
        #expect(akzent.contains("font-family: var(--font-code)"))
    }

    @Test func eigenesAufzaehlungszeichen() {
        let stil = css(["agenda-numbers": "custom", "agenda-marker": "▸"])
        #expect(stil.contains(#"content: "▸" / """#))
    }

    @Test func eigenesZeichenWirdGeprueft() {
        #expect(Theme(name: "T", gestaltung: ["agenda-marker": "✦"]).gestaltung("agenda-marker") == "✦")
        #expect(Theme(name: "T", gestaltung: ["agenda-marker": " → "]).gestaltung("agenda-marker") == "→")
        for ungueltig in ["", "abcdefghijklm", #"x" } body { color: red"#, "a\\b", "<b>", "a;b", "a\nb"] {
            #expect(Theme(name: "T", gestaltung: ["agenda-marker": ungueltig]).gestaltung("agenda-marker") == "→", "\(ungueltig)")
        }
    }

    @Test func zweiSpalten() {
        // The gap is fixed (ADR 0047): a stored value is ignored.
        #expect(!css(["split-gap": "wide"]).contains("gap: calc(var(--space-gap) * 1.5)"))
        #expect(css(["split-gap": "wide"]).contains("gap: var(--space-gap);"))
        #expect(!css().contains("border-left"))
    }

    @Test func spaltenOhneTrennlinie() throws {
        // The divider line between columns no longer exists; older Themes lose the setting on loading.
        #expect(GestaltungsSchema.option("split-divider") == nil)
        #expect(!css(["split-divider": "on"]).contains("::before { content: \"\"; position: absolute; top: 0; bottom: 0; left: calc("))
        let json = ##"{"name":"Alt","kennung":"k","gestaltung":{"split-divider":"on","split-gap":"wide"}}"##
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.gestaltungswerte == ["split-gap": "wide"])
    }

    @Test func farbeDerAufzaehlungszeichen() {
        #expect(css(["agenda-number-color": "text"]).contains(".agenda > li::before { content: counter(agenda) \".\" / \"\"; color: var(--color-text);"))
        #expect(css(["agenda-number-color": "muted"]).contains("color: var(--color-text-muted); font-family"))
        #expect(GestaltungsSchema.option("agenda-number-color")?.beschriftung == "Farbe")
        #expect(GestaltungsSchema.option("agenda-numbers")?.beschriftung == "Zählweise")
    }

    @Test func nurTokensKeineFestenFarbenOderTransform() {
        let alle = GestaltungsSchema.optionen.flatMap { option in option.auswahl.map { (option.name, $0.wert) } }
        for (name, wert) in alle {
            let stil = css([name: wert])
            // Color and gradient as the background of a Vorlage also use only Token references without their own colors (ADR 0012).
            #expect(TokenFarbenRegel.farbliterale(inCSS: stil).isEmpty, "\(name)=\(wert)")
            #expect(!stil.contains("transform"), "\(name)=\(wert)")
            #expect(!stil.contains("animation"), "\(name)=\(wert)")
        }
    }

    @Test func steckenImGeruestUndImExport() {
        let theme = Theme(name: "T", gestaltung: ["title-align": "start"])
        let slide = Slide(id: "s", html: "<h2>S</h2>")
        let deck = Deck(sprache: "de", slides: [slide], theme: theme)
        let dokument = FolienGeruest.dokument(fuer: slide, in: deck)
        #expect(dokument.contains("align-items: flex-start; text-align: left"))
        // The design comes after the base style and thus wins.
        #expect(dokument.range(of: ".title-slide { background")!.lowerBound > dokument.range(of: "section[aria-roledescription] {")!.lowerBound)
        #expect(HTMLExport.stil(theme).contains("align-items: flex-start; text-align: left"))
    }

    @Test func agendaBehaeltIhreListenansage() {
        let slide = Slide(id: "a", html: #"<h2>Agenda</h2><ol class="agenda"><li>A</li></ol>"#)
        #expect(FolienGeruest.dokument(fuer: slide, in: Deck(sprache: "de", slides: [slide])).contains(#"<ol class="agenda" role="list">"#))
    }
}

@Suite("Contrast of the design")
struct GestaltungKontrastTests {
    private func befunde(_ werte: [String: String], farben: [String: String] = [:]) -> [Befund] {
        let theme = Theme(name: "T", werte: farben, gestaltung: werte)
        return Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [], theme: theme)).filter { $0.regel == .kontrast }
    }

    @Test func standardthemeHatKeineBefunde() {
        for option in GestaltungsSchema.optionen {
            for wahl in option.auswahl {
                let gefunden = befunde([option.name: wahl.wert])
                // Dachzeile in accent color on an accent area is the only unreadable single choice in the default.
                if option.name == "section-kicker-color", wahl.wert == "accent" { continue }
                #expect(gefunden.isEmpty, "\(option.name)=\(wahl.wert): \(gefunden.map(\.meldung))")
            }
        }
    }

    @Test func flaecheBringtIhrPaarMit() {
        let paare = Theme(name: "T", gestaltung: ["section-background": "surface"]).kontrastpaare
        #expect(paare.contains { $0.vordergrund == "color-heading" && $0.hintergrund == "color-surface" })
    }

    @Test func oberzeileInAkzentAufAkzentflaecheIstBefund() {
        let gefunden = befunde(["section-kicker-color": "accent"])
        #expect(gefunden.count == 1)
        #expect(gefunden.first?.meldung.contains("Section") == true)
    }

    @Test func agendaNummernInAkzentWerdenGeprueft() {
        let hell = ["color-accent": "#d0d8ff"]
        #expect(befunde([:], farben: hell).isEmpty == false)  // on-accent on a light accent
        let nummern = befunde(["agenda-number-color": "accent"], farben: ["color-accent": "#9db0ff", "color-on-accent": "#000000"])
        #expect(nummern.contains { $0.meldung.contains("Agenda") })
    }

    @Test func keinPaarDoppelt() {
        let paare = Theme(name: "T", gestaltung: ["title-background": "background"]).kontrastpaare
        let schluessel = paare.map { "\($0.vordergrund)|\($0.hintergrund)" }
        #expect(Set(schluessel).count == schluessel.count)
    }
}

@Suite("Agent sees the design")
struct AgentGestaltungTests {
    @Test func themeLesenNenntGestaltung() {
        var deck = Deck(sprache: "de", slides: [], theme: Theme(name: "T", gestaltung: ["agenda-numbers": "dash"]))
        var w = AgentWerkzeuge()
        let ergebnis = w.fuehreAus(name: "theme_lesen", eingabe: [:], deck: &deck)
        #expect(ergebnis.inhalt["gestaltung"]?["agenda-numbers"]?.text == "dash")
    }
}

@Suite("Sample slides of the design")
struct GestaltungMusterfolienTests {
    @Test func jederBereichHatEineMusterfolieOhneBefunde() {
        for bereich in GestaltungsSchema.bereiche {
            let slide = GestaltungsSchema.musterfolie(fuer: bereich)
            #expect(Regelwerk.standard.pruefe(slide).isEmpty, "\(bereich)")
            #expect(slide.folientitel != nil, "\(bereich)")
        }
    }

    @Test func musterfolieZeigtDenBereich() {
        #expect(GestaltungsSchema.musterfolie(fuer: "Section").folienart == .section)
        #expect(GestaltungsSchema.musterfolie(fuer: "Agenda").folienart == .agenda)
        #expect(GestaltungsSchema.musterfolie(fuer: "Agenda").html.contains("<ol>") && GestaltungsSchema.musterfolie(fuer: "Agenda").html.contains("<p>"))
        #expect(GestaltungsSchema.musterfolie(fuer: "Titel + Inhalt").html.contains("<hgroup>"))
        #expect(GestaltungsSchema.musterfolie(fuer: "Titel + Inhalt").html.contains("<ul>"))
        #expect(GestaltungsSchema.musterfolie(fuer: "Zwei Spalten").html.contains(#"class="columns""#))
    }
}
