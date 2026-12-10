import Foundation
import Testing
@testable import DevDeckCore

/// The agent sees more than the users: all check rules plus writing aids that apply only to it (ADR 0033).
@Suite("Agent tool rules_read")
struct AgentRulesTests {
    private func read() -> ToolResult {
        var deck = Deck(language: "de", slides: [])
        var w = AgentTools()
        return w.runFrom(name: "rules_read", input: [:], deck: &deck)
    }

    @Test func returnsAllCheckRulesWithWCAG() {
        let e = read()
        #expect(!e.isError)
        let rules = e.content["check_rules"]?.list ?? []
        #expect(rules.map { $0["identifier"]?.text } == RuleCatalog.all.map(\.identifier))
        let alt = rules.first { $0["identifier"]?.text == RuleID.textAlternative.rawValue }
        #expect(alt?["steps"]?.list?.map(\.text) == ["violation"])
        #expect(alt?["check_type"]?.text == "automatically")
        #expect(alt?["wcag"]?.list?.first?["number"]?.text == "1.1.1")
        #expect(alt?["fix"]?.text?.isEmpty == false)
        // The background covers area (violation) as well as gradient and image (notice); “Text on image” is internal.
        let background = rules.first { $0["identifier"]?.text == RuleID.background.rawValue }
        #expect(background?["steps"]?.list?.map(\.text) == ["violation", "to_check"])
        #expect(!rules.contains { $0["identifier"]?.text == RuleID.textOnImage.rawValue })
        // Rules for self-checking are included too, without a level.
        let themselves = rules.filter { $0["check_type"]?.text == "themselves" }
        #expect(!themselves.isEmpty && themselves.allSatisfy { $0["steps"]?.list?.isEmpty == true })
    }

    @Test func returnsWritingAidsOnlyForTheAgent() {
        let helpers = read().content["writing_aids"]?.list ?? []
        #expect(helpers.count >= 5)
        for h in helpers { #expect(h["title"]?.text?.isEmpty == false && h["text"]?.text?.isEmpty == false) }
        // Users see only check rules: writing aids have no number and are not in RegelID.
        #expect(helpers.allSatisfy { $0["number"] == nil })
        #expect(AgentWritingAids.all.count == helpers.count)
    }

    @Test func isDefinedAndInPromptMentioned() {
        #expect(AgentTools.definitions.contains { $0["name"]?.text == "rules_read" })
        #expect(AgentContext.systemPrompt.contains("rules_read"))
    }
}
