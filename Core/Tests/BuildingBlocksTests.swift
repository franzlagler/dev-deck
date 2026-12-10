import Testing
@testable import DevDeckCore

@Suite("Building blocks in the scaffold")
struct BuildingBlocksTests {
    private func document(_ html: String) -> String {
        let slide = Slide(id: "s", html: "<h2>T</h2>" + html)
        return SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide]))
    }

    // MARK: Flow

    @Test func flowKeepsListAnnouncement() {
        let html = document(#"<ol class="flow-horizontal"><li>A</li><li>B</li></ol>"#)
        #expect(html.contains(#"<ol class="flow-horizontal" role="list">"#))
    }

    @Test func existingRoleIsNotDuplicated() {
        let html = document(#"<ul class="group-vertical" role="list"><li>A</li></ul>"#)
        #expect(html.contains(#"<ul class="group-vertical" role="list">"#))
        #expect(!html.contains(#"role="list" role="list""#))
    }

    @Test func arrowsAreForScreenReaderSilent() {
        // The arrows are drawn shapes without text: there is nothing a screen reader could read out.
        let html = document("")
        #expect(!html.contains(#"content: "→""#))
        #expect(!html.contains(#"content: "↓""#))
        #expect(!html.contains(#"content: "↑""#))
        #expect(html.contains(#"> li + li::before, .cycle > li + li::before { content: "";"#))
    }

    @Test func ulAndOlSeeEqualFrom() {
        let html = document("")
        #expect(html.contains(":is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical) > li"))
        #expect(!html.contains("ol.flow"))
        #expect(!html.contains("ul.group"))
    }

    @Test func eachListKeepsTheirListAnnouncement() {
        // Custom bullets instead of list-style: WebKit then needs role="list" for the announcement.
        #expect(document("<ul><li>A</li></ul>").contains(#"<ul role="list"><li>A</li></ul>"#))
        #expect(document("<ol><li>A</li></ol>").contains(#"<ol role="list"><li>A</li></ol>"#))
    }

    // MARK: Hierarchy

    @Test func hierarchyWrapsTextsInNode() {
        let html = document("<ul class=\"hierarchy\"><li>App<ul><li>Core</li><li>Helfer</li></ul></li></ul>")
        #expect(html.contains(#"<ul class="hierarchy" role="list"><li><span class="node">App</span><ul role="list"><li><span class="node">Core</span></li><li><span class="node">Helfer</span></li></ul></li></ul>"#))
    }

    @Test func hierarchyKeepsMarkupAndEscaping() {
        let html = document(#"<ul class="hierarchy"><li><strong>A &amp; B</strong> <code>&lt;T&gt;</code><ol><li class="x">C</li></ol></li></ul>"#)
        #expect(html.contains(#"<span class="node"><strong>A &amp; B</strong> <code>&lt;T&gt;</code></span>"#))
        #expect(html.contains(#"<ol role="list"><li class="x"><span class="node">C</span></li></ol>"#))
    }

    @Test func hierarchyTextStaysForScreenReaderEqual() {
        let original = "<ul class=\"hierarchy\"><li>App<ul><li>Core</li></ul></li></ul>"
        let fragment = HTMLFragment(BuildingBlocks.prepare(original))
        #expect(fragment.root.text == HTMLFragment(original).root.text)
    }

    // MARK: Styling

    @Test func designUsesExistingTokens() {
        let html = document("")
        for className in [".flow-horizontal", ".flow-vertical", ".group-horizontal", ".group-vertical", ".hierarchy", ".box", "mark {"] {
            #expect(html.contains(className), "\(className)")
        }
        #expect(html.contains("border: var(--border-width) solid var(--color-box-border)"))
        #expect(html.contains("background: var(--color-accent)"))
        #expect(html.contains("color: var(--color-on-accent)"))
    }

    @Test func buildingBlocksProduceNoFindings() {
        let slide = Slide(id: "s", html: """
        <h2>T</h2>
        <ol class="flow-horizontal"><li>A</li><li><mark>B</mark></li></ol>
        <ul class="group-vertical"><li>X <mark>Y</mark></li></ul>
        <ul class="hierarchy"><li>App<ul><li>Core</li></ul></li></ul>
        <div class="box"><p>Hinweis</p></div>
        """)
        #expect(Rules.standard.check(slide).isEmpty)
    }

    // MARK: Highlight (ADR 0024)

    @Test func entireTextInMarkHighlightsTheBoxHighlight() {
        #expect(document(#"<ol class="flow-horizontal"><li>A</li><li><mark>B</mark></li></ol>"#)
            .contains(#"<ol class="flow-horizontal" role="list"><li>A</li><li data-highlight><mark>B</mark></li></ol>"#))
        #expect(document("<ul class=\"group-horizontal\"><li>\n  <mark>B <code>x</code></mark>\n</li></ul>").contains("<li data-highlight>"))
    }

    @Test func markInTextMarksOnlyThePlace() {
        let html = document(#"<ol class="flow-horizontal"><li>Erst <mark>B</mark></li><li><mark>A</mark> und B</li><li><mark>A</mark><mark>B</mark></li></ol>"#)
        #expect(!html.contains("data-highlight>"))
    }

    @Test func hierarchyNodeWithMark() {
        let html = document(#"<ul class="hierarchy"><li><mark>App</mark><ul><li>Core</li></ul></li></ul>"#)
        #expect(html.contains(#"<li data-highlight><span class="node"><mark>App</mark></span><ul role="list">"#))
    }

    @Test func highlightingFromTheTheme() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains("mark { background: var(--color-accent); color: var(--color-on-accent);"))
        #expect(style.contains(":is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical) > li[data-highlight], .hierarchy li[data-highlight] > .node {"))
        // In the highlighted box, mark carries no second area.
        #expect(style.contains("> .node) mark { background: none; color: inherit; padding: 0; }"))
        #expect(!style.contains(".accent"))
    }

    @Test func textInBoxStaysInFlow() {
        // No flex in the box: otherwise every inline element (mark, strong, code) becomes its own block.
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains(":is(.flow-horizontal, .flow-vertical) > li { flex: 1; position: relative; align-content: center; text-align: center; }"))
        #expect(style.contains(":is(.group-horizontal, .group-vertical) > li { align-content: center; text-align: center; }"))
    }

    @Test func groupStacked() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains(".group-vertical { grid-template-columns: 1fr; }"))
        #expect(style.contains(".group-horizontal { grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); }"))
        #expect(style.contains(".flow-vertical { flex-direction: column; align-items: center; }"))
    }
}
