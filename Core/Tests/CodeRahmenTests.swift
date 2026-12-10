import Foundation
import Testing
@testable import DevDeckCore

/// Border of code blocks: its own setting in the group „Code“, without a border by default –
/// the borders of the boxes do not apply here.
@Suite("Border of code blocks")
struct CodeRahmenTests {
    @Test func eigeneTokensInDerGruppeCode() throws {
        let breite = try #require(TokenSchema.token("code-border-width"))
        #expect(breite.gruppe == .code)
        #expect(breite.standardwert == "0px")
        #expect(breite.erbtVon == nil)
        #expect(breite.bereich == 0...10 && breite.schritt == 1)
        #expect(breite.editorTitel == "Rahmenstärke")
        let farbe = try #require(TokenSchema.token("color-code-border"))
        #expect(farbe.gruppe == .code)
        #expect(farbe.erbtVon == "color-box-border")
        #expect(farbe.editorTitel == "Rahmen")
        #expect(Array(TokenGruppe.code.tokens.map(\.name).prefix(4)) == ["color-code-background", "color-code-text", "color-code-border", "code-border-width"])
        #expect(Theme.standard.wert("code-border-width") == "0px")
    }

    @Test func stylesheetNutztDenEigenenRahmen() {
        #expect(FolienGeruest.folienStil.contains("pre { background: var(--color-code-background); color: var(--color-code-text); border: var(--code-border-width) solid var(--color-code-border);"))
        #expect(TokenSchema.token("border-width")?.beschreibung == "Kästen und Callouts; bei 0 grenzt nur die Fläche ab")
        #expect(TokenSchema.token("color-box-border")?.beschreibung == "Kästen, Abläufe, Gruppen und Hierarchie")
    }

    @Test func englisch() {
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(TokenSchema.token("code-border-width")?.editorTitel == "Border width")
            #expect(TokenSchema.token("color-code-border")?.editorTitel == "Border")
        }
    }
}
