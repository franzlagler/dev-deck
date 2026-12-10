import Foundation
import Testing
@testable import DevDeckCore

@Suite("Token-Schema")
struct TokenSchemaTests {
    @Test func enthaeltDieVereinbartenTokens() {
        let namen = TokenSchema.tokens.map(\.name)
        #expect(namen == [
            "color-background", "color-text", "color-text-muted", "color-heading", "color-link",
            "color-surface", "color-accent", "color-on-accent",
            "color-border", "color-box-border",
            "font-body", "font-heading", "font-code",
            "font-weight-heading", "letter-spacing-heading", "line-height-heading", "line-height-text",
            "size-base", "size-scale", "size-code",
            "space-slide", "space-block", "space-gap", "space-box-y", "space-box-x",
            "radius", "radius-small", "border-width", "line-width", "shadow-offset",
            "color-code-background", "color-code-text", "color-code-border", "code-border-width",
            "syntax-keyword", "syntax-string", "syntax-number", "syntax-function", "syntax-comment",
            "callout-style", "color-info", "color-info-surface", "color-success", "color-success-surface",
            "color-warning", "color-warning-surface", "color-error", "color-error-surface",
            "color-chart-grid", "color-chart-border", "color-chart-1", "color-chart-2", "color-chart-3",
            "color-chart-4", "color-chart-5", "color-chart-6", "table-lines-weight",
        ])
        #expect(Set(namen).count == namen.count)
    }

    @Test func gruppeErgibtSichAusDemPraefix() {
        #expect(TokenSchema.token("color-text")?.gruppe == .farben)
        #expect(TokenSchema.token("size-scale")?.gruppe == .groessen)
        #expect(TokenSchema.token("space-gap")?.gruppe == .abstaende)
        #expect(TokenSchema.token("radius")?.gruppe == .kaesten)
    }

    @Test func jederStandardwertIstGueltig() {
        for token in TokenSchema.tokens {
            #expect(token.pruefe(token.standardwert) == nil, "\(token.name)")
        }
    }

    @Test func kontrastpaareVerweisenAufFarbTokens() {
        for paar in TokenSchema.kontrastpaare {
            #expect(TokenSchema.token(paar.vordergrund)?.art == .farbe)
            #expect(TokenSchema.token(paar.hintergrund)?.art == .farbe)
        }
        #expect(TokenSchema.kontrastpaare.contains { $0.vordergrund == "color-heading" && $0.minimum == 3 })
        #expect(TokenSchema.kontrastpaare.contains { $0.vordergrund == "color-on-accent" && $0.hintergrund == "color-accent" && $0.minimum == 4.5 })
        for syntax in ["syntax-keyword", "syntax-string", "syntax-number", "syntax-function", "syntax-comment"] {
            // Code sits on a background of its own (which takes the surface when it has no value of its own).
            #expect(TokenSchema.kontrastpaare.contains { $0.vordergrund == syntax && $0.hintergrund == "color-code-background" && $0.minimum == 4.5 }, "\(syntax)")
        }
    }

    @Test func wertpruefung() {
        let farbe = TokenSchema.token("color-text")!
        #expect(farbe.pruefe("#123456") == nil)
        #expect(farbe.pruefe("blau") != nil)
        let groesse = TokenSchema.token("size-base")!
        #expect(groesse.pruefe("40px") == nil)
        #expect(groesse.pruefe("20px") != nil)      // below 24px
        #expect(groesse.pruefe("2em") != nil)
        let radius = TokenSchema.token("radius")!
        #expect(radius.pruefe("0px") == nil)
        #expect(radius.pruefe("12px") == nil)
        #expect(radius.pruefe("rund") != nil)
        let schrift = TokenSchema.token("font-body")!
        #expect(schrift.pruefe("Inter, sans-serif") == nil)
        #expect(schrift.pruefe("  ") != nil)
        #expect(schrift.pruefe("x; color: red") != nil) // no CSS injection
    }
}

@Suite("Theme")
struct ThemeTests {
    @Test func standardThemeErfuelltAlleKontrastpaare() {
        let theme = Theme.standard
        for paar in TokenSchema.kontrastpaare {
            let v = Farbe(css: theme.wert(paar.vordergrund))!
            let h = Farbe(css: theme.wert(paar.hintergrund))!
            #expect(v.kontrast(zu: h) >= paar.minimum, "\(paar.vordergrund) auf \(paar.hintergrund)")
        }
    }

    @Test func fehlenderTokenBekommtStandardwert() {
        let theme = Theme(name: "Alt", werte: ["color-text": "#111111"])
        #expect(theme.wert("color-text") == "#111111")
        #expect(theme.wert("color-background") == TokenSchema.token("color-background")!.standardwert)
    }

    @Test func cssEnthaeltAlleTokensInSchemaReihenfolge() {
        let css = Theme(name: "X", werte: ["color-text": "#111111"]).css
        #expect(css.hasPrefix(":root {"))
        #expect(css.contains("--color-text: #111111;"))
        let positionen = TokenSchema.tokens.compactMap { css.range(of: "--\($0.name):")?.lowerBound }
        #expect(positionen.count == TokenSchema.tokens.count)
        #expect(positionen == positionen.sorted())
    }

    @Test func ungueltigerWertGehtNichtInsCSS() {
        let css = Theme(name: "X", werte: ["font-body": "x; } body { display:none"]).css
        #expect(!css.contains("display:none"))
        #expect(css.contains("--font-body: \(TokenSchema.token("font-body")!.standardwert);"))
    }

    @Test func alterSpaceWertWirdUebernommen() throws {
        let json = #"{"name":"Alt","schemaVersion":1,"werte":{"space":"64px"}}"#
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.wert("space-slide") == "64px")
        #expect(theme.werte["space"] == nil)
    }

    @Test func eigenerNeuerWertHatVorrang() throws {
        let json = #"{"name":"Alt","schemaVersion":1,"werte":{"space":"64px","space-slide":"80px"}}"#
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(theme.wert("space-slide") == "80px")
    }

    @Test func unbekannteTokensWerdenIgnoriert() {
        let theme = Theme(name: "X", werte: ["color-zukunft": "#123456"])
        #expect(!theme.css.contains("color-zukunft"))
    }
}

@Suite("Theme im Deck-Package")
struct ThemePackageTests {
    @Test func themeWirdGespeichertUndGelesen() throws {
        var deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        deck.theme = Theme(name: "Firma", werte: ["color-accent": "#004488"])
        let package = try deck.package()
        #expect(package.fileWrappers?["theme.json"] != nil)
        #expect(try Deck(package: package) == deck)
    }

    @Test func deckOhneThemeBekommtStandard() throws {
        let manifest = #"{"sprache":"de","slides":["a"]}"#
        let package = FileWrapper(directoryWithFileWrappers: [
            "manifest.json": FileWrapper(regularFileWithContents: Data(manifest.utf8)),
            "slides": FileWrapper(directoryWithFileWrappers: ["a.html": FileWrapper(regularFileWithContents: Data("<h2>A</h2>".utf8))]),
        ])
        #expect(try Deck(package: package).theme == .standard)
    }

    @Test func neuesDeckHatStandardTheme() {
        #expect(Deck.neu(sprache: "de").theme == .standard)
    }
}

@Suite("Hell oder dunkel")
struct HellDunkelTests {
    @Test func nachDemHintergrund() {
        #expect(!Theme.standard.istDunkel)
        #expect(ThemeBibliothek.mitgeliefert.first { $0.kennung == "editor" }?.istDunkel == true)
        #expect(Theme(name: "T", werte: ["color-background": "#1c1c1e"]).istDunkel)
        #expect(!Theme(name: "T", werte: ["color-background": "#f2f2f7"]).istDunkel)
    }
}
