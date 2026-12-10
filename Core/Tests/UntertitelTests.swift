import Foundation
import Testing
@testable import DevDeckCore

@Suite("Untertitel in Vorlagen")
struct UntertitelVorlagenTests {
    private let deck = Deck(sprache: "de", slides: [])

    @Test func titelUndUntertitelAlsGruppe() {
        let html = Vorlage.leer.html(in: deck)
        #expect(html == "<hgroup>\n  <h2>Titel</h2>\n  <p>Untertitel</p>\n</hgroup>")
    }

    @Test func welcheVorlagenEinenUntertitelHaben() {
        let mit = Vorlage.allCases.filter { $0.html(in: deck).contains("<hgroup>") }
        #expect(mit == [.titelfolie, .agenda, .leer])
        // Statement and Section never have it.
        #expect(!Vorlage.statement.html(in: deck).contains("<hgroup>"))
        #expect(!Vorlage.section.html(in: deck).contains("<hgroup>"))
    }

    @Test(arguments: Vorlage.allCases)
    func ohneBefunde(_ vorlage: Vorlage) {
        let slide = Slide(id: "v", html: vorlage.html(in: deck))
        #expect(Regelwerk.standard.pruefe(slide).isEmpty, "\(vorlage.name)")
        #expect(slide.folientitel != nil)
    }

    @Test func neueSlideMitUntertitel() {
        var d = Deck(sprache: "de", slides: [])
        let id = d.neueSlide(nach: nil, vorlage: .leer)
        #expect(d.slides.first { $0.id == id }?.html.contains("<hgroup>") == true)
    }

    @Test func textfassungNenntDenUntertitel() {
        let slide = Slide(id: "a", html: Vorlage.leer.html(in: deck))
        let text = Textfassung.html(fuer: Deck(sprache: "de", slides: [slide]), mitNotizen: false)
        let ueberschrift = text.range(of: "<h2>Folie 1: Titel</h2>")!.upperBound
        let untertitel = text.range(of: "<p>Untertitel</p>")!.lowerBound
        #expect(ueberschrift < untertitel)
        #expect(!text[ueberschrift..<untertitel].contains("<li>"))
    }
}

@Suite("Gestaltung von Untertitel und Folientitel")
struct UntertitelGestaltungTests {
    private func css(_ werte: [String: String] = [:]) -> String {
        Gestaltung.css(fuer: Theme(name: "T", gestaltung: werte))
    }

    @Test func schriftDesUntertitelsIstWaehlbar() {
        let option = GestaltungsSchema.option("subtitle-font")
        #expect(option?.bereich == "Titelfolie" && option?.beschriftung == "Schrift des Untertitels")
        #expect(option?.standardwert == "text")
        #expect(option?.auswahl.map(\.wert) == ["text", "heading", "code"])
        #expect(css().contains(".title-slide hgroup > p { font-family: inherit; }"))
        #expect(css(["subtitle-font": "heading"]).contains(".title-slide hgroup > p { font-family: var(--font-heading); }"))
        #expect(css(["subtitle-font": "code"]).contains(".title-slide hgroup > p { font-family: var(--font-code); }"))
    }

    @Test func untertitelStandard() {
        #expect(css().contains("hgroup > p { color: var(--color-text-muted); }"))
    }

    @Test func farbeIstWaehlbarDieGroesseNicht() {
        // The color of the subtitle belongs to the framed Titelfolie; on free slides it is always muted.
        #expect(css(["subtitle-color": "accent"]).contains(".title-slide hgroup > p { color: var(--color-accent); }"))
        #expect(css(["subtitle-color": "accent"]).contains("hgroup > p { color: var(--color-text-muted); }"))
        let option = GestaltungsSchema.option("subtitle-color")
        #expect(option?.bereich == "Titelfolie")
        #expect(option?.beschriftung == "Farbe des Untertitels")
        #expect(GestaltungsSchema.option("subtitle-size") == nil)
    }

    @Test func untertitelPasstSichDerFlaecheAn() {
        // On a Titelfolie in accent color the secondary text takes the text color of the surface.
        #expect(css(["title-background": "accent"]).contains(".title-slide hgroup > p { color: var(--color-on-accent);"))
    }

    @Test func untertitelInAkzentWirdGeprueft() {
        let paare = Theme(name: "T", gestaltung: ["subtitle-color": "accent", "title-background": "surface"]).kontrastpaare
        #expect(paare.contains { $0.vordergrund == "color-accent" && $0.hintergrund == "color-surface" && $0.grund == "Titelfolie: Farbe des Untertitels" })
        // On free slides the subtitle is never in accent: no pair against the background.
        #expect(!paare.contains { $0.vordergrund == "color-accent" && $0.hintergrund == "color-background" && ($0.grund ?? "").contains("Untertitel") })
        let theme = Theme(name: "T", gestaltung: ["subtitle-color": "accent", "title-background": "accent"])
        let befunde = Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [], theme: theme)).filter { $0.regel == .kontrast }
        #expect(befunde.contains { $0.meldung.contains("Untertitel") })
    }

    @Test func folientitelFreierFolienIstFest() {
        // Alignment and size of the title of free slides are no longer set by the Theme (ADR 0047): stored values do not apply.
        let stil = css(["content-title-align": "center", "content-title-size": "4xl"])
        #expect(stil.contains("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup { text-align: left; }"))
        #expect(stil.contains("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup > h2 { font-size: var(--size-2xl); }"))
        #expect(GestaltungsSchema.option("content-title-align")?.festgelegt == true)
    }

    @Test func folientitelStandardBleibtWieBisher() {
        let stil = css()
        #expect(stil.contains("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup { text-align: left; }"))
        #expect(stil.contains("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup > h2 { font-size: var(--size-2xl); }"))
    }
}

@Suite("Untertitel ohne Klasse")
struct UntertitelOhneKlasseTests {
    @Test func klasseWirdBeimOeffnenEntfernt() {
        #expect(Klassen.migriert(#"<hgroup><h2>T</h2><p class="subtitle">U</p></hgroup>"#) == "<hgroup><h2>T</h2><p>U</p></hgroup>")
        #expect(Klassen.migriert(#"<p class="muted subtitle">x</p>"#) == #"<p class="muted">x</p>"#)
    }

    @Test func nichtMehrImKlassensystem() {
        #expect(!Klassen.katalog.map(\.name).contains("subtitle"))
        #expect(!AgentKontext.systemPrompt.contains("subtitle"))
        #expect(AgentKontext.systemPrompt.contains("<hgroup><h2>Titel</h2><p>Untertitel</p></hgroup>"))
        #expect(!FolienGeruest.folienStil.contains(".subtitle"))
        #expect(FolienGeruest.folienStil.contains("hgroup > p {"))
    }

    /// ADR 0072: every paragraph in the group is the subtitle, before or after the title; the styles do not depend on the order.
    @Test func reihenfolgeInDerGruppeIstEgal() {
        for quelle in [FolienGeruest.folienStil, Gestaltung.css(fuer: Theme(name: "T")), Gestaltung.css(fuer: Theme(name: "T", gestaltung: ["subtitle-color": "accent"]))] {
            #expect(!quelle.contains("hgroup > h2 ~ p"))
        }
        #expect(AgentKontext.systemPrompt.contains("vor oder nach dem Titel"))
    }
}
