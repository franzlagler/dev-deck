import Testing
@testable import DevDeckCore

/// Checks a slide with a valid Folientitel plus `inhalt` and returns the rules of the Befunde.
private func rules(_ content: String) -> [RuleID] {
    let slide = Slide(id: "s", html: "<h2>Titel</h2>\n" + content)
    // The paragraph hint is not part of what these tests check: they insert elements without <p>.
    return Rules.standard.check(slide).map(\.rule).filter { $0 != .paragraphs && $0 != .tablesNames }
}

@Suite("Regel „Überschriftenebenen“ – Überschriften überspringen keine Ebene")
struct HeadingsRuleTests {
    @Test func gaplessHierarchyIsOk() {
        #expect(rules("<h3>A</h3><h4>B</h4><h3>C</h3>").isEmpty)
    }

    @Test func jumpBackIsOk() {
        #expect(rules("<h3>A</h3><h4>B</h4><h5>C</h5><h3>D</h3>").isEmpty)
    }

    @Test func h1OnH3IsFinding() {
        #expect(rules("<h4>Zu tief</h4>") == [.headings])
    }

    @Test func h2OnH4IsFinding() {
        #expect(rules("<h3>A</h3><h5>B</h5>") == [.headings])
    }

    @Test func multipleJumpsYieldAFinding() {
        #expect(rules("<h4>A</h4><h6>B</h6>") == [.headings])
    }
}

@Suite("Regel „Textalternativen“ – Bilder haben eine Textalternative")
struct TextAlternativeRuleTests {
    @Test func imageWithAltTextIsOk() {
        #expect(rules(#"<img src="a.png" alt="Architekturübersicht">"#).isEmpty)
    }

    @Test func imageWithoutAltIsFinding() {
        #expect(rules(#"<img src="a.png">"#) == [.textAlternative])
    }

    @Test func emptyAltIsDecorative() {
        // alt="" is already decorative according to HTML (implicit role „presentation“); no role needed.
        #expect(rules(#"<img src="a.png" alt="">"#).isEmpty)
        #expect(rules(#"<img src="a.png" alt="" role="presentation">"#).isEmpty)
        #expect(rules(#"<img src="a.png" alt="" role="none">"#).isEmpty)
        #expect(rules(#"<img src="a.png" alt="" aria-hidden="true">"#).isEmpty)
    }

    @Test func altFromWhitespaceCountsAsEmpty() {
        #expect(rules(#"<img src="a.png" alt="   ">"#) == [.textAlternative])
    }

    @Test func svgWithTitleOrLabelIsOk() {
        #expect(rules(#"<svg role="img"><title>Logo</title></svg>"#).isEmpty)
        #expect(rules(#"<svg role="img" aria-label="Logo"></svg>"#).isEmpty)
        #expect(rules(#"<svg aria-hidden="true"></svg>"#).isEmpty)
    }

    @Test func svgWithoutTextAlternativeIsFinding() {
        #expect(rules(#"<svg><circle r="4"></circle></svg>"#) == [.textAlternative])
    }

    @Test func eachMissingImageAFinding() {
        #expect(rules(#"<img src="a.png"><img src="b.png">"#) == [.textAlternative, .textAlternative])
    }
}

@Suite("Regel „Sprache“ – Sprache")
struct LanguageRuleTests {
    @Test func deckWithValidLanguageIsOk() {
        for language in ["de", "en", "de-at", "zh-hant-tw"] {
            let deck = Deck(language: language, slides: [])
            #expect(Rules.standard.check(deck).isEmpty, "\(language)")
        }
    }

    @Test func deckWithoutLanguageIsDeckFinding() {
        let deck = Deck(language: "  ", slides: [])
        let findings = Rules.standard.check(deck)
        #expect(findings.map(\.rule) == [.language])
        #expect(findings.first?.slideID == nil)
    }

    @Test func deckWithInvalidLanguageIsDeckFinding() {
        let deck = Deck(language: "German", slides: [])
        #expect(Rules.standard.check(deck).map(\.rule) == [.language])
    }

    @Test func languageSwitchInSlideMustValidBe() {
        #expect(rules(#"<p lang="en">Hello</p>"#).isEmpty)
        #expect(rules(#"<p lang="englisch">Hello</p>"#) == [.language])
        #expect(rules(#"<p lang="">Hello</p>"#) == [.language])
    }
}

@Suite("Regel „Linktexte“ – sprechende Links")
struct LinkRuleTests {
    @Test func descriptiveLinkIsOk() {
        #expect(rules(#"<a href="https://x.dev">Swift-Dokumentation zu Concurrency</a>"#).isEmpty)
    }

    @Test func genericLinkTextIsFinding() {
        for text in ["here", "Here", "klick hier", "more", "Link", "click here", "read more", "Mehr erfahren"] {
            #expect(rules(#"<a href="https://x.dev">\#(text)</a>"#) == [.links], "\(text)")
        }
    }

    @Test func bareURLIsFinding() {
        #expect(rules(#"<a href="https://x.dev/a">https://x.dev/a</a>"#) == [.links])
        #expect(rules(#"<a href="https://x.dev">www.x.dev</a>"#) == [.links])
    }

    @Test func emptyLinkIsFinding() {
        #expect(rules(#"<a href="https://x.dev"></a>"#) == [.links])
    }

    @Test func ariaLabelAndImageAltCountAsText() {
        #expect(rules(#"<a href="https://x.dev" aria-label="Projekt auf GitHub">hier</a>"#).isEmpty)
        #expect(rules(#"<a href="https://x.dev"><img src="g.png" alt="Projekt auf GitHub"></a>"#).isEmpty)
    }

    @Test func anchorWithoutHrefIsNoLink() {
        #expect(rules(#"<a id="sprungziel"></a>"#).isEmpty)
    }
}

@Suite("Regel „Tabellenköpfe“ – Tabellen haben Kopfzellen")
struct TablesRuleTests {
    @Test func tableWithHeaderCellsIsOk() {
        #expect(rules("<table><tr><th>Name</th></tr><tr><td>A</td></tr></table>").isEmpty)
    }

    @Test func tableWithoutHeaderCellsIsFinding() {
        #expect(rules("<table><tr><td>A</td></tr></table>") == [.tables])
    }

    @Test func layoutTableIsExempt() {
        #expect(rules(#"<table role="presentation"><tr><td>A</td></tr></table>"#).isEmpty)
    }
}

@Suite("Regel „Tabellen mit Namen“ – Hinweis ohne Beschriftung")
struct TablesNamesRuleTests {
    private func findings(_ html: String) -> [Finding] {
        Rules.standard.check(Slide(id: "t", html: html)).filter { $0.rule == .tablesNames }
    }

    @Test func tableWithoutNamesIsHint() {
        let b = findings("<table><tr><th>A</th></tr></table>")
        #expect(b.count == 1)
        #expect(b.first?.step == .toCheck)
    }

    @Test func captionOrAriaExistsANames() {
        #expect(findings("<table><caption>Umsatz</caption><tr><th>A</th></tr></table>").isEmpty)
        #expect(findings(#"<table aria-label="Umsatz"><tr><th>A</th></tr></table>"#).isEmpty)
        #expect(findings(#"<table aria-labelledby="t"><tr><th>A</th></tr></table>"#).isEmpty)
    }

    @Test func emptyCaptionCountsNot() {
        #expect(findings("<table><caption> </caption><tr><th>A</th></tr></table>").count == 1)
        #expect(findings(#"<table aria-label=" "><tr><th>A</th></tr></table>"#).count == 1)
    }

    @Test func decorativeTableIsExempt() {
        #expect(findings(#"<table role="presentation"><tr><td>A</td></tr></table>"#).isEmpty)
    }

    @Test func chartHasAOwnMessage() {
        let normal = findings("<table><tr><th>A</th></tr></table>")
        let chart = findings(#"<table class="chart-bar"><tr><th>A</th></tr></table>"#)
        #expect(chart.count == 1)
        #expect(chart.first?.message != normal.first?.message)
    }
}

@Suite("Regel „Bewegung“ – reduzierte Bewegung")
struct MotionRuleTests {
    @Test func slideWithoutAnimationIsOk() {
        #expect(rules("<style>p { color: inherit; }</style><p>x</p>").isEmpty)
    }

    @Test func noSlideTitleIsViolationMultipleAreAHint() {
        func steps(_ html: String) -> [Finding.Step] {
            Rules.standard.check(Slide(id: "s", html: html)).filter { $0.rule == .slideTitle }.map(\.step)
        }
        #expect(steps("<p>Nur Text</p>") == [.violation])
        #expect(steps("<h2></h2><p>x</p>") == [.violation])
        #expect(steps("<h2>Eins</h2><h2>Zwei</h2>") == [.toCheck])
        #expect(steps("<h2>Eins</h2>").isEmpty)
    }

    @Test func animationWithoutReducedMotionIsFinding() {
        #expect(rules("<style>p { animation: puls 1s infinite; }</style><p>x</p>") == [.motion])
        #expect(rules("<style>p { transition: opacity 1s; }</style><p>x</p>") == [.motion])
    }

    @Test func motionIsAlwaysOnlyAHint() {
        // ADR 0040: during a talk the audience cannot turn off motion; prefers-reduced-motion only protects the export.
        let b = Rules.standard.check(Slide(id: "s", html: "<h2>T</h2><style>p { animation: puls 1s; }</style><p>x</p>"))
        #expect(b.map(\.step) == [.toCheck])
        #expect(b[0].message.contains("5 Sekunden"))
    }

    @Test func animationWithReducedMotionIsAnywayAHint() {
        let css = """
        <style>
        p { animation: puls 1s infinite; }
        @media (prefers-reduced-motion: reduce) { p { animation: none; } }
        </style><p>x</p>
        """
        #expect(rules(css) == [.motion])
    }

    @Test func animationInStyleAttributeIsAHint() {
        // Inline styles cannot be turned off via media query.
        #expect(rules(#"<p style="animation: puls 1s">x</p>"#) == [.motion])
        let step = Rules.standard.check(Slide(id: "s", html: #"<h2>T</h2><p style="animation: puls 1s">x</p>"#)).first?.step
        #expect(step == .toCheck)
    }

    @Test func marqueeIsFinding() {
        #expect(rules("<marquee>Laufschrift</marquee>") == [.motion])
    }
}
