import Testing
@testable import DevDeckCore

@Suite("Regel „Kontrast im Theme“ – Kontrast der Theme-Tokens")
struct KontrastRegelTests {
    private func befunde(_ werte: [String: String]) -> [Befund] {
        Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [], theme: Theme(name: "T", werte: werte)))
    }

    @Test func standardThemeHatKeinenBefund() {
        #expect(befunde([:]).isEmpty)
    }

    @Test func zuSchwacherTextIstDeckBefund() {
        let b = befunde(["color-text": "#999999"])
        #expect(b.map(\.regel) == [.kontrast, .kontrast])  // auf background und auf surface
        #expect(b.allSatisfy { $0.betrifftDeck })
        #expect(b.first?.meldung.hasPrefix("Theme: Text auf ") == true)
        #expect(b.first?.meldung.contains("4.5") == true)
    }

    @Test func ueberschriftBrauchtNur3zu1() {
        // #8a8a8a auf Weiß ≈ 3.5 : 1 und auf der Fläche ≈ 3.2 : 1 – für Überschriften genug, für Fließtext nicht.
        // (Auf der Fläche stehen Überschriften in Callouts.)
        #expect(befunde(["color-heading": "#8a8a8a"]).isEmpty)
        #expect(!befunde(["color-heading": "#a0a0a0"]).isEmpty)
    }

    @Test func textAufAkzent() {
        #expect(befunde(["color-accent": "#ffcc00", "color-on-accent": "#ffffff"]).map(\.regel) == [.kontrast])
    }
}

@Suite("Regel „Farben aus dem Theme“ – Slide-Farben nur aus Tokens")
struct TokenFarbenRegelTests {
    private func regeln(_ inhalt: String) -> [RegelID] {
        Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>Titel</h2>\n" + inhalt)).map(\.regel).filter { $0 != .absaetze }
    }

    private func stufen(_ inhalt: String) -> [Befund.Stufe] {
        Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>Titel</h2>\n" + inhalt)).filter { $0.regel == .tokenFarben }.map(\.stufe)
    }

    @Test func festeFarbenSindNurEinHinweis() {
        // ADR 0040: Der Kontrast fester Farben ist nicht gesichert, aber kein Verstoß – wo auch immer die Farbe steht.
        #expect(stufen(#"<p style="color: #333">x</p>"#) == [.zuPruefen])
        #expect(stufen(#"<p style="background-color: rgb(200, 0, 0)">x</p>"#) == [.zuPruefen])
        #expect(stufen("<style>p { color: #333; }</style>") == [.zuPruefen])
        #expect(stufen(##"<svg><title>t</title><rect fill="#ff0000"/></svg>"##) == [.zuPruefen])
    }

    @Test func mehrereOrteGebenEinenHinweis() {
        #expect(stufen(#"<style>p { color: #333; }</style><p style="color: red">x</p>"#) == [.zuPruefen])
    }

    @Test func tokenFarbenSindErlaubt() {
        #expect(regeln("<style>p { color: var(--color-text-muted); background: var(--color-surface); }</style>").isEmpty)
        #expect(regeln(#"<p style="color: var(--color-link)">x</p>"#).isEmpty)
    }

    @Test func schluesselwoerterOhneEigeneFarbeSindErlaubt() {
        #expect(regeln("<style>p { color: inherit; border-color: currentColor; background: transparent; }</style>").isEmpty)
    }

    @Test func festeFarbenSindBefund() {
        #expect(regeln("<style>p { color: #333; }</style>") == [.tokenFarben])
        #expect(regeln(#"<p style="background-color: rgb(200, 0, 0)">x</p>"#) == [.tokenFarben])
        #expect(regeln("<style>.box { border: 2px solid red; }</style>") == [.tokenFarben])
        #expect(regeln("<style>p { color: hsl(0 50% 50%); }</style>") == [.tokenFarben])
    }

    @Test func transparenzAusTokenIstBefund() {
        #expect(regeln("<style>p { color: color-mix(in srgb, var(--color-text) 60%, transparent); }</style>") == [.tokenFarben])
    }

    @Test func eigeneVariableMitFesterFarbeIstBefund() {
        #expect(regeln("<style>:root { --meine-farbe: #ff0000; }</style>") == [.tokenFarben])
    }

    @Test func inlineSVGMitFesterFarbeIstBefund() {
        #expect(regeln(##"<svg aria-hidden="true"><rect fill="#e33"/></svg>"##) == [.tokenFarben])
        #expect(regeln(#"<svg aria-hidden="true"><rect fill="var(--color-accent)" stroke="currentColor"/><path fill="none"/></svg>"#).isEmpty)
    }

    @Test func idSelektorenUndTexteSindKeineFarben() {
        #expect(regeln("<style>#add { font-weight: bold; } p::before { content: \"#fff red\"; }</style>").isEmpty)
        #expect(regeln("<p>Die Farbe #fff ist weiß und red ist rot.</p>").isEmpty)
        #expect(regeln("<style>p { background: url(\"bild-#fff.png\"); }</style>").isEmpty)
    }

    @Test func mehrereFarbenEinBefund() {
        #expect(regeln("<style>p { color: #111; background: #eee; }</style>") == [.tokenFarben])
    }

    @Test func veraltetesFontColor() {
        #expect(regeln(#"<font color="red">x</font>"#) == [.tokenFarben])
    }
}
