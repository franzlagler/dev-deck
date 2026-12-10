import Foundation
import Testing
@testable import DevDeckCore

/// Hard shadow below boxes (ADR 0074): an offset in the border color, off by default.
@Suite("Schattenversatz")
struct SchattenTests {
    @Test func tokenInDerGruppeKaesten() throws {
        let t = try #require(TokenSchema.token("shadow-offset"))
        #expect(t.gruppe == .kaesten)
        #expect(t.standardwert == "0px")
        #expect(t.erbtVon == nil)
        #expect(t.bereich == 0...16 && t.schritt == 1)
        #expect(t.inPixeln)
        #expect(t.editorTitel == "Schattenversatz")
        #expect(Theme.standard.wert("shadow-offset") == "0px")
    }

    @Test func nurPixelWerteImBereich() throws {
        let t = try #require(TokenSchema.token("shadow-offset"))
        #expect(t.pruefe("12px") == nil)
        #expect(t.pruefe("0px") == nil)
        #expect(t.pruefe("17px") != nil)
        #expect(t.pruefe("-2px") != nil)
        #expect(t.pruefe("red") != nil)
    }

    @Test func kaestenWerfenDenSchatten() {
        let stil = FolienGeruest.folienStil
        let schatten = "box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-box-border);"
        // Flow, group, hierarchy, box, cycle, pyramid, matrix (header and data cells): one shadow per rule.
        #expect(stil.contains("border-radius: var(--radius); padding: var(--space-box-y) var(--space-box-x); \(schatten)"))
        #expect(stil.contains("border-radius: var(--radius); padding: var(--space-box-y) var(--space-box-x); align-content: center; text-align: center; \(schatten)"))
        #expect(stil.contains("border-radius: var(--radius); padding: var(--space-box-y) var(--space-box-x); text-align: center; \(schatten)"))
        #expect(stil.components(separatedBy: schatten).count == 5)
        // Empty matrix cells are not boxes.
        #expect(stil.contains(".matrix td:empty { background: none; border: 0; box-shadow: none; }"))
        // Code blocks cast it in the color of their border.
        #expect(stil.contains("overflow-wrap: anywhere; box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-code-border); }"))
    }

    @Test func pfeileSitzenHinterDemSchatten() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains(":is(.flow-horizontal, .cycle) > li + li::before { left: calc(-1 * var(--space-gap) - var(--border-width) + var(--abstand) + var(--shadow-offset)); width: calc(var(--space-gap) - 2 * var(--abstand) - var(--shadow-offset)); }"))
        #expect(stil.contains("top: calc(-1 * var(--space-gap) - var(--border-width) + var(--abstand) + var(--shadow-offset)); height: calc(var(--space-gap) - 2 * var(--abstand) - var(--shadow-offset));"))
    }

    @Test func calloutsMitRahmenWerfenDenSchattenInIhrerFarbe() {
        let css = Gestaltung.css(fuer: Theme(name: "T", werte: ["callout-style": "border"]))
        for v in ["info", "success", "warning", "error"] {
            #expect(css.contains(".callout-\(v) { box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-\(v)); border: var(--border-width) solid var(--color-\(v)); }"), "\(v)")
        }
    }

    @Test func schattenPasstInDieLuecke() {
        // A shadow wider than the gap between the boxes covers the arrows.
        for theme in ThemeBibliothek.festeOriginale {
            let versatz = Double(theme.wert("shadow-offset").dropLast(2)) ?? 0
            let luecke = Double(theme.wert("space-gap").dropLast(2)) ?? 0
            #expect(versatz * 2 <= luecke, "\(theme.name)")
        }
    }

    @Test func englisch() {
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(TokenSchema.token("shadow-offset")?.editorTitel == "Shadow offset")
        }
    }
}
