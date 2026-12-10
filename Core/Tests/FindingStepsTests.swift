import Foundation
import Testing
@testable import DevDeckCore

/// Violation (proven) and “Notice” (the app cannot judge it reliably) – ADR 0031.
@Suite("Finding levels")
struct FindingStepsTests {
    /// Title slide on an image, half black, half white, without veil: the rule “Text on image” triggers.
    private func imageDeck(html: String = "<hgroup><h2>Titel</h2><p>Untertitel</p></hgroup>") -> Deck {
        var s = Slide(id: "a", html: html, background: .image("foto.png"), slideType: .titleSlide)
        s.imageFade = false
        return Deck(language: "de", slides: [s], media: ["foto.png": ImageAndTextTests.image(links: 0, right: 1)])
    }

    private func withoutTitle() -> Deck {
        Deck(language: "de", slides: [Slide(id: "b", html: "<p>ohne Titel</p>")])
    }

    @Test func provenIsAViolation() {
        let findings = Rules.standard.check(withoutTitle())
        #expect(!findings.isEmpty)
        #expect(findings.allSatisfy { $0.step == .violation })
    }

    @Test func textOnImageIsToCheck() {
        let findings = Rules.standard.check(imageDeck()).filter { $0.rule == .textOnImage }
        #expect(findings.count == 1)
        #expect(findings.first?.step == .toCheck)
    }

    @Test func nameAndIdentifierTheSteps() {
        #expect(Finding.Step.violation.name == "Violation")
        #expect(Finding.Step.toCheck.name == "Notice")
        #expect(Finding.Step.toCheck.symbol == "exclamationmark.triangle.fill")
        #expect(Finding.Step.violation.symbol == "xmark.octagon.fill")
        let en = Localization.$overwritten.withValue("en") { Finding.Step.allCases.map(\.name) }
        #expect(en == ["Violation", "Notice"])
    }

    // MARK: Warning before presenting and export

    @Test func toCheckResolvesNoWarningFrom() {
        #expect(Talk.openProblems(in: imageDeck()) == 0)
        #expect(Talk.openProblems(in: withoutTitle()) > 0)
    }

    @Test func counterWithFinishedFindingsAreEqual() {
        // The app computes the findings once (cached) and counts from that, instead of rechecking on every rebuild.
        for deck in [imageDeck(), withoutTitle()] {
            let findings = Rules.standard.check(deck)
            #expect(Talk.openProblems(in: deck, findings: findings) == Talk.openProblems(in: deck))
            #expect(Talk.toCheck(findings: findings) == Talk.toCheck(in: deck))
        }
    }

    @Test func toCheckIsAnywayCounted() {
        #expect(Talk.toCheck(in: imageDeck()) == 1)
        #expect(Talk.toCheck(in: withoutTitle()) == 0)
    }

    // MARK: Agent

    @Test func agentIsOnlyOfViolationsLocked() {
        var d = imageDeck(html: "<hgroup><h2>Titel</h2><p>Untertitel</p></hgroup><p>Hallo</p>")
        var w = AgentTools()
        _ = w.runFrom(name: "slide_read", input: ["slide_id": "a"], deck: &d)
        let e = w.runFrom(name: "slide_replace", input: ["slide_id": "a", "alt": "Hallo", "new": "Hi"], deck: &d)
        #expect(!e.isError)
        #expect(d.slides[0].html.contains("Hi"))
    }

    @Test func agentProvidesTheStepInFinding() {
        var d = imageDeck()
        var w = AgentTools()
        let e = w.runFrom(name: "slide_read", input: ["slide_id": "a"], deck: &d)
        let finding = e.content["findings"]?.list?.first
        #expect(finding?["step"]?.text == "to_check")
        #expect(e.content["to_check"]?.number == 1)
        #expect(e.content["violations"]?.number == 0)
    }

    @Test func overviewCountsSeparate() {
        var d = imageDeck()
        var w = AgentTools()
        let e = w.runFrom(name: "deck_overview", input: [:], deck: &d)
        let slide = e.content["slides"]?.list?.first
        #expect(slide?["violations"]?.number == 0)
        #expect(slide?["to_check"]?.number == 1)
    }

    @Test func agentWhiteWhatToCheckMeans() {
        let text = AgentContext.systemPrompt
        #expect(text.contains("to_check"))
        #expect(text.contains("does not block"))
    }
}
