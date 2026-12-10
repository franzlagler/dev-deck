import Foundation
import Testing
@testable import DevDeckCore

@Suite("Untertitel in Vorlagen")
struct SubtitleLayoutsTests {
    private let deck = Deck(language: "de", slides: [])

    @Test func titleAndSubtitleAsGroup() {
        let html = SlideLayout.empty.html(in: deck)
        #expect(html == "<hgroup>\n  <h2>Titel</h2>\n  <p>Untertitel</p>\n</hgroup>")
    }

    @Test func whichLayoutsASubtitleHave() {
        let with = SlideLayout.allCases.filter { $0.html(in: deck).contains("<hgroup>") }
        #expect(with == [.titleSlide, .agenda, .empty])
        // Statement and Section never have it.
        #expect(!SlideLayout.statement.html(in: deck).contains("<hgroup>"))
        #expect(!SlideLayout.section.html(in: deck).contains("<hgroup>"))
    }

    @Test(arguments: SlideLayout.allCases)
    func withoutFindings(_ layout: SlideLayout) {
        let slide = Slide(id: "v", html: layout.html(in: deck))
        #expect(Rules.standard.check(slide).isEmpty, "\(layout.name)")
        #expect(slide.slideTitle != nil)
    }

    @Test func newSlideWithSubtitle() {
        var d = Deck(language: "de", slides: [])
        let id = d.newSlide(by: nil, layout: .empty)
        #expect(d.slides.first { $0.id == id }?.html.contains("<hgroup>") == true)
    }

    @Test func textVersionNamesTheSubtitle() {
        let slide = Slide(id: "a", html: SlideLayout.empty.html(in: deck))
        let text = TextVersion.html(for: Deck(language: "de", slides: [slide]), withNotes: false)
        let heading = text.range(of: "<h2>Folie 1: Titel</h2>")!.upperBound
        let subtitle = text.range(of: "<p>Untertitel</p>")!.lowerBound
        #expect(heading < subtitle)
        #expect(!text[heading..<subtitle].contains("<li>"))
    }
}

@Suite("Gestaltung von Untertitel und Folientitel")
struct SubtitleDesignTests {
    private func css(_ values: [String: String] = [:]) -> String {
        Design.css(for: Theme(name: "T", design: values))
    }

    @Test func fontOfTheSubtitleIsSelectable() {
        let option = DesignSchema.option("subtitle-font")
        #expect(option?.range == "Title slide" && option?.label == "Subtitle font")
        #expect(option?.defaultValue == "text")
        #expect(option?.selection.map(\.value) == ["text", "heading", "code"])
        #expect(css().contains(".title-slide hgroup > p { font-family: inherit; }"))
        #expect(css(["subtitle-font": "heading"]).contains(".title-slide hgroup > p { font-family: var(--font-heading); }"))
        #expect(css(["subtitle-font": "code"]).contains(".title-slide hgroup > p { font-family: var(--font-code); }"))
    }

    @Test func subtitleStandard() {
        #expect(css().contains("hgroup > p { color: var(--color-text-muted); }"))
    }

    @Test func colorIsSelectableTheSizeNot() {
        // The color of the subtitle belongs to the framed Titelfolie; on free slides it is always muted.
        #expect(css(["subtitle-color": "accent"]).contains(".title-slide hgroup > p { color: var(--color-accent); }"))
        #expect(css(["subtitle-color": "accent"]).contains("hgroup > p { color: var(--color-text-muted); }"))
        let option = DesignSchema.option("subtitle-color")
        #expect(option?.range == "Title slide")
        #expect(option?.label == "Subtitle color")
        #expect(DesignSchema.option("subtitle-size") == nil)
    }

    @Test func subtitleFitsItselfTheAreaAn() {
        // On a Titelfolie in accent color the secondary text takes the text color of the surface.
        #expect(css(["title-background": "accent"]).contains(".title-slide hgroup > p { color: var(--color-on-accent);"))
    }

    @Test func subtitleInAccentIsChecked() {
        let pairs = Theme(name: "T", design: ["subtitle-color": "accent", "title-background": "surface"]).contrastPairs
        #expect(pairs.contains { $0.foreground == "color-accent" && $0.background == "color-surface" && $0.reason == "Title slide: Subtitle color" })
        // On free slides the subtitle is never in accent: no pair against the background.
        #expect(!pairs.contains { $0.foreground == "color-accent" && $0.background == "color-background" && ($0.reason ?? "").contains("Subtitle") })
        let theme = Theme(name: "T", design: ["subtitle-color": "accent", "title-background": "accent"])
        let findings = Rules.standard.check(Deck(language: "de", slides: [], theme: theme)).filter { $0.rule == .contrast }
        #expect(findings.contains { $0.message.contains("Subtitle") })
    }

    @Test func slideTitleFreeSlidesIsFixed() {
        // Alignment and size of the title of free slides are no longer set by the Theme (ADR 0047): stored values do not apply.
        let style = css(["content-title-align": "center", "content-title-size": "4xl"])
        #expect(style.contains("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup { text-align: left; }"))
        #expect(style.contains("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup > h2 { font-size: var(--size-2xl); }"))
        #expect(DesignSchema.option("content-title-align")?.fixed == true)
    }

    @Test func slideTitleStandardStaysLikeBefore() {
        let style = css()
        #expect(style.contains("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup { text-align: left; }"))
        #expect(style.contains("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup > h2 { font-size: var(--size-2xl); }"))
    }
}

@Suite("Untertitel ohne Klasse")
struct SubtitleWithoutClassNameTests {
    @Test func classNameIsOnOpenRemoved() {
        #expect(Classes.migrated(#"<hgroup><h2>T</h2><p class="subtitle">U</p></hgroup>"#) == "<hgroup><h2>T</h2><p>U</p></hgroup>")
        #expect(Classes.migrated(#"<p class="muted subtitle">x</p>"#) == #"<p class="muted">x</p>"#)
    }

    @Test func notMoreInClassSystem() {
        #expect(!Classes.catalog.map(\.name).contains("subtitle"))
        #expect(!AgentContext.systemPrompt.contains("class=\"subtitle"))
        #expect(AgentContext.systemPrompt.contains("<hgroup><h2>Title</h2><p>Subtitle</p></hgroup>"))
        #expect(!SlidesScaffold.slidesStyle.contains(".subtitle"))
        #expect(SlidesScaffold.slidesStyle.contains("hgroup > p {"))
    }

    /// ADR 0072: every paragraph in the group is the subtitle, before or after the title; the styles do not depend on the order.
    @Test func orderInTheGroupIsIrrelevant() {
        for source in [SlidesScaffold.slidesStyle, Design.css(for: Theme(name: "T")), Design.css(for: Theme(name: "T", design: ["subtitle-color": "accent"]))] {
            #expect(!source.contains("hgroup > h2 ~ p"))
        }
        #expect(AgentContext.systemPrompt.contains("before or after the title"))
    }
}
