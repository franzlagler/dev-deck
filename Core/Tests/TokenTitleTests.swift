import Foundation
import Testing
@testable import DevDeckCore

/// Tokens are internal (ADR 0019): the UI names them with title and description, never with their name.
@Suite("Titles of the tokens")
struct TokenTitleTests {
    @Test func everyTokenHasATitle() {
        for token in TokenSchema.tokens {
            #expect(TokenSchema.title[token.name] != nil, "\(token.name)")
            #expect(token.titleText != token.descriptionText, "\(token.name)")
            #expect(!token.titleText.contains("--"), "\(token.name)")
        }
        let title = TokenSchema.tokens.map(\.titleText)
        #expect(Set(title).count == title.count)
    }

    @Test func contrastFindingNamesTitle() {
        let theme = Theme(name: "T", values: ["color-text": "#bbbbbb"])
        let messages = Rules.standard.check(Deck(language: "de", slides: [], theme: theme)).map(\.message)
        #expect(messages.contains { $0.hasPrefix("Theme: Text on Background has only") })
        #expect(!messages.contains { $0.contains("--") })
    }

    @Test func fixedColorsReferOnClasses() {
        let finding = Rules.standard.check(Slide(id: "a", html: #"<h2>T</h2><p style="color: #ff0000">x</p>"#))
        #expect(finding.count == 1)
        #expect(!finding[0].message.contains("var(--"))
        #expect(finding[0].message.contains("muted"))
    }
}
