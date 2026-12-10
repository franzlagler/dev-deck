import Foundation
import Testing
@testable import DevDeckCore

@Suite("Neue Tokens: Typografie, Linien, Code, Callouts")
struct NeueTokensTests {
    private let neu = [
        "font-weight-heading", "letter-spacing-heading", "line-height-text", "line-height-heading", "size-code",
        "color-border", "border-width", "color-code-background", "color-code-text",
        "color-info", "color-info-surface", "color-success", "color-success-surface",
        "color-warning", "color-warning-surface", "color-error", "color-error-surface",
    ]

    @Test func alleSiebzehnSindImSchema() {
        for name in neu { #expect(TokenSchema.token(name) != nil, "\(name)") }
        #expect(TokenSchema.tokens.count == 57)  // dazu „line-width“, „shadow-offset“, der Rahmen von Code-Blöcken und acht Diagramm-Tokens
    }

    @Test func standardwerteEntsprechenDemBisherigenAussehen() {
        let t = Theme(name: "T")
        #expect(t.wert("font-weight-heading") == "700")
        #expect(t.wert("letter-spacing-heading") == "0em")
        #expect(t.wert("line-height-text") == "1.4")
        #expect(t.wert("line-height-heading") == "1.15")
        #expect(t.wert("size-code") == "1")
        #expect(t.wert("border-width") == "3px")
    }

    @Test func farbenErbenVonBestehendenTokens() {
        let t = Theme(name: "T", werte: ["color-text-muted": "#333333", "color-surface": "#eeeeee", "color-text": "#111111"])
        #expect(t.wert("color-border") == "#333333")
        #expect(t.wert("color-code-background") == "#eeeeee")
        #expect(t.wert("color-code-text") == "#111111")
        for variante in ["info", "success", "warning", "error"] {
            #expect(t.wert("color-\(variante)-surface") == "#eeeeee", "\(variante)")
        }
        // Eigene Werte gehen vor.
        #expect(Theme(name: "T", werte: ["color-border": "#000000"]).wert("color-border") == "#000000")
        #expect(TokenSchema.token("color-border")?.erbtVon == "color-text-muted")
    }

    @Test func standardHatGetoenteCallouts() {
        for variante in ["info", "success", "warning", "error"] {
            #expect(Theme.standard.wert("color-\(variante)-surface") != Theme.standard.wert("color-surface"), "\(variante)")
        }
        #expect(Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [], theme: .standard)).isEmpty)
    }

    @Test func pruefungDerNeuenArten() {
        let gewicht = TokenSchema.token("font-weight-heading")!
        #expect(gewicht.pruefe("800") == nil)
        #expect(gewicht.pruefe("750") != nil)
        #expect(gewicht.pruefe("1000") != nil)
        let laufweite = TokenSchema.token("letter-spacing-heading")!
        #expect(laufweite.pruefe("-0.02em") == nil)
        #expect(laufweite.pruefe("0") == nil)
        #expect(laufweite.pruefe("-0.5em") != nil)
        #expect(laufweite.pruefe("2px") != nil)
        let zeile = TokenSchema.token("line-height-text")!
        #expect(zeile.pruefe("1.5") == nil)
        #expect(zeile.pruefe("1.1") != nil)
        #expect(TokenSchema.token("line-height-heading")!.pruefe("1.0") == nil)
        let code = TokenSchema.token("size-code")!
        #expect(code.pruefe("0.85") == nil)
        #expect(code.pruefe("1.4") != nil)
        let linie = TokenSchema.token("line-width")!
        #expect(linie.pruefe("2px") == nil)
        #expect(linie.pruefe("0px") != nil)
        #expect(linie.pruefe("12px") != nil)
    }

    @Test func kontrastpaare() {
        let paare = TokenSchema.kontrastpaare
        func hat(_ v: String, _ h: String, _ m: Double) -> Bool {
            paare.contains { $0.vordergrund == v && $0.hintergrund == h && $0.minimum == m }
        }
        #expect(hat("color-border", "color-background", 3))
        #expect(hat("color-code-text", "color-code-background", 4.5))
        for syntax in ["syntax-keyword", "syntax-string", "syntax-number", "syntax-function", "syntax-comment"] {
            #expect(hat(syntax, "color-code-background", 4.5), "\(syntax)")
        }
        for v in ["info", "success", "warning", "error"] {
            #expect(hat("color-text", "color-\(v)-surface", 4.5), "\(v)")
            #expect(hat("color-link", "color-\(v)-surface", 4.5), "\(v)")
            #expect(hat("color-heading", "color-\(v)-surface", 3), "\(v)")
            #expect(hat("color-\(v)", "color-\(v)-surface", 3), "\(v)")
        }
    }

    @Test func dunkleCodeBloeckeAufHellerFolie() {
        let t = Theme(name: "T", werte: ["color-code-background": "#0e1116", "color-code-text": "#e6edf3",
                                         "syntax-keyword": "#ff7b9c", "syntax-string": "#a5e3a0", "syntax-number": "#f2c46d",
                                         "syntax-function": "#7cc4ff", "syntax-comment": "#8f99a5"])
        #expect(Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [], theme: t)).isEmpty)
    }

    @Test func geruestNutztDieTokens() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains("font-family: var(--font-body); font-size: var(--size-md); line-height: var(--line-height-text);"))
        #expect(stil.contains("h1, h2, h3, h4, h5, h6 { font-family: var(--font-heading); color: var(--color-heading); font-weight: var(--font-weight-heading); letter-spacing: var(--letter-spacing-heading); line-height: var(--line-height-heading);"))
        #expect(stil.contains("pre { background: var(--color-code-background); color: var(--color-code-text);"))
        #expect(stil.contains("pre, :not(pre) > code { font-size: max(24px, calc(1em * var(--size-code))); }"))
        #expect(stil.contains("border: var(--border-width) solid var(--color-box-border)"))
        #expect(!stil.contains("3px solid"))
    }

    @Test func rahmenVonKaestenSindNurGestaltung() {
        // Kästen grenzt ihre Fläche ab; der Rahmen ist Gestaltung und braucht keinen Kontrast (WCAG 1.4.11).
        // Pfeile und Trennlinien tragen Bedeutung und bleiben bei --color-border mit 3 : 1.
        let token = TokenSchema.token("color-box-border")
        #expect(token?.erbtVon == "color-border")
        #expect(Theme(name: "T", werte: ["color-border": "#333333"]).wert("color-box-border") == "#333333")
        #expect(!TokenSchema.kontrastpaare.contains { $0.vordergrund == "color-box-border" })
        let dunkel = Theme(name: "T", werte: ["color-background": "#2c2c2e", "color-text": "#dfdfe0", "color-text-muted": "#a3a3a8",
                                              "color-heading": "#ffffff", "color-link": "#5dd8ff", "color-surface": "#38383a",
                                              "color-border": "#8e8e93", "color-box-border": "#000000",
                                              "color-code-background": "#1f1f22"])
        #expect(Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [], theme: dunkel)).filter { $0.meldung.contains("box-border") }.isEmpty)
        let stil = FolienGeruest.folienStil
        // Die Pfeile sind Flächen in --color-border (früher ein fetter Text-Pfeil in dieser Farbe).
        #expect(stil.contains(#"content: ""; position: absolute; background: var(--color-border);"#))
        #expect(stil.contains("border-top: var(--line-width) solid var(--color-border)"))
    }

    @Test func gruppenImEditor() {
        #expect(TokenSchema.token("font-weight-heading")?.gruppe == .schrift)
        #expect(TokenSchema.token("letter-spacing-heading")?.gruppe == .schrift)
        #expect(TokenSchema.token("line-height-text")?.gruppe == .schrift)
        #expect(TokenSchema.token("border-width")?.gruppe == .kaesten)
        #expect(TokenSchema.token("color-code-background")?.gruppe == .code)
        #expect(TokenSchema.token("color-warning-surface")?.gruppe == .kaesten)
    }
}
