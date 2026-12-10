import Foundation
import Testing
@testable import DevDeckCore

/// Every message and every name of the business logic that appears in the UI has an English version (ADR 0013).
/// Generates the texts once in German and once in English: identical means the translation is missing.
@Suite("English texts of the business logic")
struct EnglischeTexteTests {
    /// Words that are the same in English.
    private let gleichlautend: Set<String> = ["Standard", "Statement", "Section", "Agenda", "Normal", "Diagonal", "Text", "Video", "Info", "1.", "01", "–", "2XL", "3XL", "4XL", "Code", "Callout", "Callouts", "Hyperlinks", "Matrix", "App", "Web", "I.", "A.", "Sm", "Md", "Lg", "XL", "Element …", "Format", "Layout"]

    private func texte(_ erzeuge: () -> [String]) -> (de: [String], en: [String]) {
        let de = Lokalisierung.$ueberschrieben.withValue("de") { erzeuge() }
        let en = Lokalisierung.$ueberschrieben.withValue("en") { erzeuge() }
        return (de, en)
    }

    private func pruefe(_ erzeuge: () -> [String], sourceLocation: SourceLocation = #_sourceLocation) {
        let (de, en) = texte(erzeuge)
        #expect(!de.isEmpty && de.count == en.count, sourceLocation: sourceLocation)
        for (d, e) in zip(de, en) where !gleichlautend.contains(d) {
            #expect(d != e, "keine Übersetzung: \(d)", sourceLocation: sourceLocation)
        }
    }

    @Test func stichprobe() {
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(FolienElement.tabelle.name == "Table")
            #expect(Vorlage.titelfolie.name == "Title slide")
            #expect(Regelwerk.standard.pruefe(Slide(id: "a", html: "<h2>T</h2><table><tr><td>1</td></tr></table>")).map(\.meldung)
                    == ["Table without header cells. Mark column or row headers with <th>.",
                        "Table without a name. Add a <caption> or an aria-label so screen readers say what it is about."])
            #expect(CodeSchritte.fehler(in: Slide(id: "a", html: #"<pre><code data-steps="x">a</code></pre>"#)).first?.meldung
                    == "Code block 1: “x” is not a valid step specification. Example: 2 | 3-5 | 7, 9")
        }
        #expect(FolienElement.tabelle.name == "Tabelle")
    }

    @Test func befundeDerSlides() {
        let slides = [
            Slide(id: "a", html: "<p>ohne Titel</p>"),
            Slide(id: "b", html: "<h2>A</h2><h2>B</h2>"),
            Slide(id: "c", html: #"<h2>T</h2><h4>x</h4><img src="a.png"><img src="b.png" alt=" "><svg></svg><p lang="??">x</p>"#),
            Slide(id: "d", html: #"<h2>T</h2><a href="x"></a><a href="x">hier</a><a href="https://a.b">https://a.b</a><table><tr><td>1</td></tr></table>"#),
            Slide(id: "e", html: #"<h2>T</h2><marquee>x</marquee><style>@keyframes a {}</style><p style="animation: a 1s">x</p><p style="color: #ff0000">x</p>"#),
            Slide(id: "f", html: #"<img class="background" src="medien/a.png" alt=""><h2>T</h2>"#, hintergrund: .bild("a.png")),
            Slide(id: "g", html: "<h2>T</h2>", hintergrund: .farbe("blau")),
            Slide(id: "h", html: "<h2>T</h2>", hintergrund: .farbe("#777777")),
            Slide(id: "i", html: "<h2>T</h2>", hintergrund: .verlauf("#ffffff", "#000000")),
            Slide(id: "k", html: #"<h2>T</h2><div class="callout-warning"><p>ohne</p></div>"#),
            Slide(id: "l", html: #"<div class="section"><h2>T</h2></div>"#),
            Slide(id: "m", html: "<h2>T</h2><div>Text im Div</div>Lose Zeile<p>a<br><br>b</p>"),
            Slide(id: "j", html: #"<h2>T</h2><video src="medien/a.mp4" autoplay></video><video src="medien/b.mp4" controls muted></video>"#),
        ]
        pruefe {
            Regelwerk.standard.pruefe(Deck(sprache: "de", slides: slides)).map(\.meldung)
                + Regelwerk.standard.pruefe(Deck(sprache: "", slides: [])).map(\.meldung)
                + Regelwerk.standard.pruefe(Deck(sprache: "x y", slides: [])).map(\.meldung)
        }
    }

    @Test func befundeDesThemes() {
        var theme = Theme(name: "T", werte: ["color-text-muted": "#bbbbbb"],
                          gestaltung: ["section-kicker-color": "accent", "subtitle-color": "accent", "title-background": "color",
                                       "section-background": "color", "statement-background": "color"])
        theme.hintergruende = ["title-background": .farbe("#0b5cad"), "section-background": .farbe("#777777"),
                               "statement-background": .farbe("blau")]
        pruefe { Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [], theme: theme)).map(\.meldung) }
        // Reasons for the contrast pairs: the subtitle in accent on the area of the title slide, plus the Dachzeile and the agenda.
        let mitPaaren = Theme(name: "T", gestaltung: ["subtitle-color": "accent", "title-background": "surface", "section-kicker-color": "accent",
                                                       "agenda-number-color": "accent"])
        pruefe { mitPaaren.kontrastpaare.compactMap(\.grundText) }
    }

    @Test func verweiseMedienUndSchritte() {
        pruefe {
            [Verweisfehler(slideID: "a", verweis: "medien/x.png").meldung,
             MedienFehler.nameLeer.localizedDescription, MedienFehler.nameVergeben("a.png").localizedDescription]
                + ["1 | | 2", "x", "3-1", "1-2-3"].compactMap { angabe in
                    do { _ = try CodeSchritte.lies(angabe); return nil } catch let f as CodeSchritte.Fehler { return f.meldung } catch { return nil }
                }
                + CodeSchritte.fehler(in: Slide(id: "a", html: #"<pre><code data-steps="x">a</code></pre>"#)).map(\.meldung)
        }
    }

    @Test func ansagenBeimPraesentieren() {
        let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: #"<h2>A</h2><pre><code data-steps="1">a</code></pre>"#)])
        pruefe {
            var v = Vortrag(deck: deck)
            let erste = v.ansage
            v.weiter()
            return [erste, v.ansage, Vortrag(deck: Deck(sprache: "de", slides: [])).ansage]
        }
    }

    @Test func pruefungDerTokens() {
        pruefe {
            [TokenSchema.token("color-text")!.pruefe("blau"), TokenSchema.token("font-body")!.pruefe(""),
             TokenSchema.token("font-body")!.pruefe("a;b"), TokenSchema.token("size-scale")!.pruefe("7"),
             TokenSchema.token("size-base")!.pruefe("groß"), TokenSchema.token("size-base")!.pruefe("10px"),
             TokenSchema.token("font-weight-heading")!.pruefe("750"), TokenSchema.token("letter-spacing-heading")!.pruefe("1em"),
             TokenSchema.token("line-height-text")!.pruefe("3"), TokenSchema.token("border-width")!.pruefe("20px"),
             TokenSchema.token("space-slide")!.pruefe("300px")].compactMap { $0 }
        }
    }

    @Test func musterfolienDesThemeEditors() {
        // The preview in the Theme editor follows the app language – sample slides of the groups and of the Vorlagen.
        func folien() -> [Slide] {
            TokenGruppe.allCases.flatMap(\.musterfolien) + GestaltungsSchema.bereiche.map { GestaltungsSchema.musterfolie(fuer: $0) }
        }
        let de = Lokalisierung.$ueberschrieben.withValue("de") { folien() }
        let en = Lokalisierung.$ueberschrieben.withValue("en") { folien() }
        for (d, e) in zip(de, en) { #expect(d.html != e.html, "\(d.id)") }
        let englisch = en.map(\.html).joined()
        for deutsch in ["Quelle", "Vorher", "Nachher", "Teil 2", "Lädt alle", "Abbruch", "Warum", "Praxis", "Überblick", "Fragen"] {
            #expect(!englisch.contains(deutsch), "\(deutsch)")
        }
    }

    @Test func namen() {
        pruefe {
            var namen: [String] = FolienElement.allCases.flatMap { [$0.name, $0.beschreibung] + ($0.hinweis.map { [$0] } ?? []) }
            namen += FolienElement.gruppen.map(FolienElement.gruppenName)
            namen += Vorlage.allCases.map(\.name)
            namen += Folienart.allCases.map(\.name)
            namen += Hilfe.kapitel.flatMap { [$0.titel] + $0.abschnitte.flatMap { [$0.ueberschrift, $0.text] } }
            namen += Hilfe.kurzbefehle.flatMap { [$0.name] + $0.befehle.map(\.name) }
            namen += GestaltungsSchema.bereiche.map(GestaltungsSchema.bereichName)
            namen += GestaltungsSchema.optionen.map(\.titel)
            namen += GestaltungsSchema.optionen.flatMap { $0.auswahl.map(\.titel) }
            namen += TokenSchema.tokens.map(\.beschreibungText).filter { !$0.isEmpty }
            namen += TokenSchema.tokens.map(\.editorTitel)
            namen += TokenGruppe.allCases.flatMap(\.abschnitte).flatMap { [$0.titel, $0.fussnote].compactMap { $0 } }
            namen += TokenSchema.tokens.map(\.titelText)
            namen += TypoSkala.verhaeltnisse.map(\.name)
            namen += TokenGruppe.allCases.map(\.name)
            namen += CalloutVariante.allCases.map(\.name)
            namen += Klassen.katalog.flatMap { [$0.gruppe, $0.beschreibung] }
            namen += Fernbedienung.texte.keys.sorted().compactMap { Fernbedienung.texte[$0] }
            namen += Hintergrund.Richtung.allCases.map(\.name)
            namen += Hintergrund.Darstellung.allCases.map(\.name)
            namen += Hintergrund.vorschlaege(fuer: .standard).map(\.name)
            return namen
        }
    }

    @Test func hintergrundImTheme() {
        let titel = Slide(id: "t", html: #"<div class="title-slide"><h2>T</h2></div>"#)
        pruefe {
            [Theme.standard.hintergrundName(fuer: titel), Theme.standard.hintergrundName(fuer: Slide(id: "s", html: "<h2>S</h2>")),
             Theme(name: "T", gestaltung: ["title-background": "gradient"]).hintergrundName(fuer: titel),
             Theme(name: "T", gestaltung: ["title-background": "image"]).hintergrundName(fuer: titel)]
        }
    }
}
