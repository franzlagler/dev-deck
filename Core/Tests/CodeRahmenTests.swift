import Foundation
import Testing
@testable import DevDeckCore

/// Border of code blocks: its own setting in the group „Code“, without a border by default –
/// the borders of the boxes do not apply here.
@Suite("Border of code blocks")
struct CodeFrameTests {
    @Test func ownTokensInTheGroupCode() throws {
        let width = try #require(TokenSchema.token("code-border-width"))
        #expect(width.group == .code)
        #expect(width.defaultValue == "0px")
        #expect(width.inheritsOf == nil)
        #expect(width.range == 0...10 && width.step == 1)
        #expect(width.editorTitle == "Rahmenstärke")
        let color = try #require(TokenSchema.token("color-code-border"))
        #expect(color.group == .code)
        #expect(color.inheritsOf == "color-box-border")
        #expect(color.editorTitle == "Rahmen")
        #expect(Array(TokenGroup.code.tokens.map(\.name).prefix(4)) == ["color-code-background", "color-code-text", "color-code-border", "code-border-width"])
        #expect(Theme.standard.value("code-border-width") == "0px")
    }

    @Test func stylesheetUsesTheOwnFrame() {
        #expect(SlidesScaffold.slidesStyle.contains("pre { background: var(--color-code-background); color: var(--color-code-text); border: var(--code-border-width) solid var(--color-code-border);"))
        #expect(TokenSchema.token("border-width")?.description == "Kästen und Callouts; bei 0 grenzt nur die Fläche ab")
        #expect(TokenSchema.token("color-box-border")?.description == "Kästen, Abläufe, Gruppen und Hierarchie")
    }

    @Test func english() {
        Localization.$overwritten.withValue("en") {
            #expect(TokenSchema.token("code-border-width")?.editorTitle == "Border width")
            #expect(TokenSchema.token("color-code-border")?.editorTitle == "Border")
        }
    }
}
