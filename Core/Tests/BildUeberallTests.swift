import Foundation
import Testing
@testable import DevDeckCore

/// Hintergrundbild auf allen Folienarten, Kontrast immer garantiert (ADR 0015).
@Suite("Hintergrundbild auf allen Folienarten")
struct BildUeberallTests {
    private let inhalt = Slide(id: "i", html: "<h2>Inhalt</h2><p>Text</p>")
    private let split = Slide(id: "s", html: #"<h2>S</h2><div class="columns"><div><p>a</p></div><div><p>b</p></div></div>"#)
    private let agenda = Slide(id: "a", html: #"<h2>Agenda</h2><ol class="agenda"><li>Eins</li></ol>"#)
    private let statement = Slide(id: "st", html: "<h2>Aussage</h2>", folienart: .statement)

    /// Ein Hintergrundbild im Theme gibt es nur für Titelfolie und Section; Statement und Agenda haben Farbe und Verlauf.
    @Test func bildImThemeNurFuerTitelfolieUndSection() {
        for name in ["title-background", "section-background"] {
            #expect(GestaltungsSchema.option(name)?.auswahl.map(\.wert) == ["color", "gradient", "image"], "\(name)")
        }
        for name in ["statement-background", "agenda-background"] {
            #expect(GestaltungsSchema.option(name)?.auswahl.map(\.wert) == ["color", "gradient"], "\(name)")
        }
        #expect(GestaltungsSchema.option("agenda-background-image") == nil)
    }

    @Test func themeSiehtNurBeiTitelfolieUndSectionEinBildVor() {
        // Frühere Themes mit Bild bei Statement oder Agenda zeigen es nicht mehr: Die Wahl gilt als Farbe.
        let t = Theme(name: "T", gestaltung: ["agenda-background-image": "image", "agenda-background": "image", "statement-background": "image"])
        for slide in [agenda, statement] { #expect(!t.siehtBildVor(fuer: slide), "\(slide.id)") }
        #expect(t.hintergrundWahl("statement-background") == "color")
        #expect(t.hintergrundWahl("agenda-background") == "color")
        for slide in [inhalt, split, agenda, statement] { #expect(!Theme.standard.siehtBildVor(fuer: slide), "\(slide.id)") }
        // Freie Folien haben kein Bild im Theme (ADR 0047): Auch gespeicherte Werte älterer Themes zeigen nichts.
        let alt = Theme(name: "T", gestaltung: ["content-background-image": "image", "split-background-image": "image"])
        #expect(!alt.siehtBildVor(fuer: inhalt) && !alt.siehtBildVor(fuer: split))
        #expect(t.hintergrundName(fuer: agenda).hasPrefix("Agenda: Farbe"))
    }

    @Test func keinPlatzhalterbildAufDerAgenda() {
        let t = Theme(name: "T", gestaltung: ["agenda-background": "image"])
        let deck = Deck(sprache: "de", slides: [agenda], theme: t)
        #expect(!FolienGeruest.dokument(fuer: agenda, in: deck, platzhalter: true).contains("placeholder"))
    }

    @Test func bildAufJederFolieOhneBefund() {
        for slide in [inhalt, split, agenda, statement] {
            var s = slide
            s.hintergrund = .bild("welle.png")
            #expect(Regelwerk.standard.pruefe(s).isEmpty, "\(slide.id)")
        }
    }

    @Test func schleierUeberDieGanzeFolie() {
        let css = Gestaltung.css(fuer: .standard)
        let deckkraft = Gestaltung.inhaltsSchleierDeckkraft(fuer: .standard)
        #expect(css.contains(#"section[aria-roledescription]:has(> img.background):not([data-image-plain]):not(:has(> .title-slide, > .section, > .statement))::after { content: ""; position: absolute; inset: 0; background: var(--color-background); opacity: \#(deckkraft); z-index: 0; pointer-events: none; }"#))
    }

    /// Mischt die Hintergrundfarbe mit Deckkraft über Weiß bzw. Schwarz – wie der Browser in sRGB.
    private func mischung(_ f: Farbe, _ a: Double, ueber bild: Int) -> Farbe {
        func k(_ x: Int) -> Int { Int((a * Double(x) + (1 - a) * Double(bild)).rounded()) }
        return Farbe(rot: k(f.rot), gruen: k(f.gruen), blau: k(f.blau))
    }

    @Test(arguments: [Theme.standard,
                      Theme(name: "Dunkel", werte: ["color-background": "#0e1116", "color-text": "#e6edf3", "color-text-muted": "#a2adb9",
                                                    "color-heading": "#ffffff", "color-link": "#7cc4ff", "color-surface": "#1a1f27"]),
                      Theme(name: "Akzent", gestaltung: ["agenda-number-color": "accent"])])
    func schleierHaeltImSchlimmstenFall(_ theme: Theme) {
        let a = Double(Gestaltung.inhaltsSchleierDeckkraft(fuer: theme))!
        let grund = Farbe(css: theme.wert("color-background"))!
        var anforderungen = [("color-text", 4.5), ("color-text-muted", 4.5), ("color-link", 4.5), ("color-heading", 3.0), ("color-border", 3.0)]
        if theme.gestaltung("agenda-number-color") == "accent" { anforderungen.append(("color-accent", 4.5)) }
        for bild in [0, 255] {
            let unten = mischung(grund, a, ueber: bild)
            for (token, minimum) in anforderungen {
                #expect(Farbe(css: theme.wert(token))!.kontrast(zu: unten) >= minimum, "\(theme.name): \(token) über \(bild)")
            }
        }
    }

    @Test func statementMitSchleierAufEinemFolienbild() {
        let schleier = Gestaltung.css(fuer: Theme(name: "T"))
        #expect(schleier.contains("section[aria-roledescription]:has(> img.background):not([data-image-plain]) > .statement::before { content: \"\"; position: absolute; inset: 0;"))
    }

    @Test func musterfolieMitBildFuerJedenBereich() {
        for bereich in GestaltungsSchema.bereiche {
            let slide = GestaltungsSchema.musterfolie(fuer: bereich, mitHintergrundbild: true)
            #expect(slide.hintergrund?.art == .bild, "\(bereich)")
            #expect(Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [slide])).isEmpty, "\(bereich)")
        }
    }
}
