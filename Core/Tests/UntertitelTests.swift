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
        // Statement und Section haben ihn nie.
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
        // Die Farbe des Untertitels gehört zur gerahmten Titelfolie; auf freien Folien ist er immer gedämpft.
        #expect(css(["subtitle-color": "accent"]).contains(".title-slide hgroup > p { color: var(--color-accent); }"))
        #expect(css(["subtitle-color": "accent"]).contains("hgroup > p { color: var(--color-text-muted); }"))
        let option = GestaltungsSchema.option("subtitle-color")
        #expect(option?.bereich == "Titelfolie")
        #expect(option?.beschriftung == "Farbe des Untertitels")
        #expect(GestaltungsSchema.option("subtitle-size") == nil)
    }

    @Test func untertitelPasstSichDerFlaecheAn() {
        // Auf einer Titelfolie in Akzentfarbe wird der Nebentext zur Textfarbe der Fläche.
        #expect(css(["title-background": "accent"]).contains(".title-slide hgroup > p { color: var(--color-on-accent);"))
    }

    @Test func untertitelInAkzentWirdGeprueft() {
        let paare = Theme(name: "T", gestaltung: ["subtitle-color": "accent", "title-background": "surface"]).kontrastpaare
        #expect(paare.contains { $0.vordergrund == "color-accent" && $0.hintergrund == "color-surface" && $0.grund == "Titelfolie: Farbe des Untertitels" })
        // Auf freien Folien ist der Untertitel nie in Akzent: kein Paar gegen den Hintergrund.
        #expect(!paare.contains { $0.vordergrund == "color-accent" && $0.hintergrund == "color-background" && ($0.grund ?? "").contains("Untertitel") })
        let theme = Theme(name: "T", gestaltung: ["subtitle-color": "accent", "title-background": "accent"])
        let befunde = Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [], theme: theme)).filter { $0.regel == .kontrast }
        #expect(befunde.contains { $0.meldung.contains("Untertitel") })
    }

    @Test func folientitelFreierFolienIstFest() {
        // Ausrichtung und Größe des Titels freier Folien legt das Theme nicht mehr fest (ADR 0047): Gespeicherte Werte gelten nicht.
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

    /// ADR 0072: Jeder Absatz in der Gruppe ist der Untertitel, vor oder nach dem Titel; die Stile hängen nicht an der Reihenfolge.
    @Test func reihenfolgeInDerGruppeIstEgal() {
        for quelle in [FolienGeruest.folienStil, Gestaltung.css(fuer: Theme(name: "T")), Gestaltung.css(fuer: Theme(name: "T", gestaltung: ["subtitle-color": "accent"]))] {
            #expect(!quelle.contains("hgroup > h2 ~ p"))
        }
        #expect(AgentKontext.systemPrompt.contains("vor oder nach dem Titel"))
    }
}
