import Testing
@testable import DevDeckCore

@Suite("Rule “Slide title” – exactly one slide title")
struct SlideTitleRuleTests {
    let rules = Rules.standard

    @Test func slideWithASlideTitleHasNoFinding() {
        let slide = Slide(id: "s1", html: "<h2>Willkommen</h2><p>Text</p>")
        #expect(rules.check(slide).isEmpty)
    }

    @Test func slideWithoutSlideTitleHasFinding() {
        let slide = Slide(id: "s1", html: "<p>Nur Text</p>")
        let findings = rules.check(slide)
        #expect(findings.count == 1)
        #expect(findings.first?.rule == .slideTitle)
        #expect(findings.first?.slideID == "s1")
    }

    @Test func slideWithTwoSlideTitlesHasFinding() {
        let slide = Slide(id: "s1", html: "<h2>Eins</h2><h2>Zwei</h2>")
        #expect(rules.check(slide).map(\.rule) == [.slideTitle])
    }

    @Test func emptySlideTitleCountsNot() {
        let slide = Slide(id: "s1", html: "<h2>   </h2>")
        #expect(rules.check(slide).map(\.rule) == [.slideTitle])
    }

    @Test func slideTitleIsReadOut() {
        let slide = Slide(id: "s1", html: "<h2>  Async <code>await</code> </h2>")
        #expect(slide.slideTitle == "Async await")
    }

    @Test func missingSlideTitleIsNil() {
        #expect(Slide(id: "s1", html: "<p>x</p>").slideTitle == nil)
    }
}
