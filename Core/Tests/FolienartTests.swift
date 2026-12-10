import Foundation
import Testing
@testable import DevDeckCore

/// The Folienart is a property of the slide, not a class in the HTML (ADR 0016).
@Suite("Folienart")
struct SlideTypeTests {
    @Test func kindsAndClasses() {
        #expect(SlideType.allCases == [.standard, .titleSlide, .agenda, .section, .statement, .fullscreen])
        #expect(SlideType.titleSlide.className == "title-slide")
        #expect(SlideType.section.className == "section")
        #expect(SlideType.statement.className == "statement")
        #expect(SlideType.standard.className == nil)
        #expect(SlideType.titleSlide.name == "Titelfolie")
    }

    @Test func scaffoldWrapsTheContentA() {
        let slide = Slide(id: "s", html: "<p>Kapitel 2</p>\n<h2>Barrierefreiheit</h2>", slideType: .section)
        let html = SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide]))
        #expect(html.contains("<div class=\"section\">\n<p>Kapitel 2</p>\n<h2>Barrierefreiheit</h2>\n</div>"))
        let standard = Slide(id: "t", html: "<h2>T</h2>")
        #expect(!SlidesScaffold.document(for: standard, in: Deck(language: "de", slides: [standard])).contains("class=\"section\""))
    }

    @Test func backgroundImageStandsBeforeTheShell() {
        let slide = Slide(id: "s", html: "<h2>T</h2>", background: .image("welle.png"), slideType: .titleSlide)
        let html = SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide]))
        #expect(html.contains("<img class=\"background\" src=\"media/welle.png\" alt=\"\">\n<div class=\"title-slide\">\n<h2>T</h2>\n</div>"))
    }

    @Test func isInPackageStored() throws {
        let d = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>", slideType: .statement), Slide(id: "b", html: "<h2>B</h2>")])
        let loaded = try Deck(package: d.package())
        #expect(loaded == d)
        #expect(loaded.slides.map(\.slideType) == [.statement, .standard])
    }

    @Test func oldShellIsOnOpenForProperty() throws {
        let alt = "<div class=\"section\">\n  <p>Teil 1</p>\n  <h2>Grundlagen</h2>\n</div>"
        let loaded = try Deck(package: Deck(language: "de", slides: [Slide(id: "a", html: alt)]).package())
        #expect(loaded.slides[0].slideType == .section)
        #expect(loaded.slides[0].html == "<p>Teil 1</p>\n<h2>Grundlagen</h2>")
    }

    @Test func shellInHTMLIsAFinding() {
        let findings = Rules.standard.check(Slide(id: "a", html: #"<div class="statement"><h2>Aussage</h2></div>"#))
            .filter { $0.rule == .slideType }
        #expect(findings.count == 1)
        #expect(findings.first?.message.contains("slide_type_set") == true)
        #expect(Rules.standard.check(Slide(id: "a", html: "<h2>Aussage</h2>", slideType: .statement)).isEmpty)
    }

    @Test func layoutsSetTheSlideType() {
        var d = Deck(language: "de", slides: [])
        let id = d.newSlide(by: nil, layout: .section)
        let slide = d.slides.first { $0.id == id }!
        #expect(slide.slideType == .section)
        #expect(!slide.html.contains("class=\"section\""))
        #expect(slide.html.contains("<h2>"))
        #expect(Rules.standard.check(slide).isEmpty)
        #expect(Layout.titleSlide.slideType == .titleSlide)
        #expect(Layout.statement.slideType == .statement)
        #expect(Layout.empty.slideType == .standard)
    }

    @Test func agendaCountsSectionsBySlideType() {
        var d = Deck(language: "de", slides: [])
        _ = d.newSlide(by: nil, layout: .section)
        let id = d.newSlide(by: nil, layout: .section)
        #expect(d.slides.first { $0.id == id }!.html.contains("Teil 2"))
    }

    @Test func themeDetectsTheLayoutAnTheSlideType() {
        let t = Theme(name: "T", design: ["title-background": "image"])
        #expect(t.providesImageBefore(for: Slide(id: "a", html: "<h2>T</h2>", slideType: .titleSlide)))
        #expect(!t.providesImageBefore(for: Slide(id: "a", html: "<h2>T</h2>")))
    }

    @Test func agentSetsTheSlideType() {
        var d = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        var w = AgentTools()
        let e = w.runFrom(name: "slide_type_set", input: ["slide_id": "a", "slide_type": "section"], deck: &d)
        #expect(!e.isError)
        #expect(d.slides[0].slideType == .section)
        #expect(w.runFrom(name: "slide_read", input: ["slide_id": "a"], deck: &d).content["slide_type"]?.text == "section")
        #expect(w.runFrom(name: "slide_type_set", input: ["slide_id": "a", "slide_type": "poster"], deck: &d).isError)
        #expect(AgentTools.definitions.contains { $0["name"]?.text == "slide_type_set" })
        #expect(!AgentContext.systemPrompt.contains(#"<div class="title-slide">"#))
    }
}

@Suite("Lean class system")
struct SlimClassesTests {
    private let style = SlidesScaffold.slidesStyle

    @Test func columnsReplaceSplitAndTiles() {
        #expect(style.contains(":is(.columns, .columns-2-1, .columns-1-2) { display: grid; gap: var(--space-gap); }"))
        #expect(style.contains(".columns { grid-template-columns: repeat(auto-fit, minmax(min(320px, 100%), 1fr)); }"))
        #expect(style.contains(".columns-2-1 { grid-template-columns: 2fr 1fr; }"))
        #expect(style.contains(".columns-1-2 { grid-template-columns: 1fr 2fr; }"))
        #expect(!style.contains("wide-left") && !style.contains("wide-right"))
        #expect(style.contains("section[aria-roledescription] > :is(.columns, .columns-2-1, .columns-1-2) { flex: 1; min-height: 0; grid-auto-rows: minmax(0, 1fr); margin: 0; }"))
        for alt in [".split-50-50", ".split-33-66", ".tiles", ".surface"] {
            #expect(!style.contains(alt), "\(alt)")
        }
    }

    @Test func oldClassesAreRenamed() {
        #expect(Classes.migrated(#"<div class="split-50-50"><div>a</div></div>"#) == #"<div class="columns"><div>a</div></div>"#)
        #expect(Classes.migrated(#"<div class="split-33-66">x</div>"#) == #"<div class="columns-1-2">x</div>"#)
        #expect(Classes.migrated(#"<div class="split-66-33">x</div>"#) == #"<div class="columns-2-1">x</div>"#)
        #expect(Classes.migrated(#"<div class="tiles">x</div>"#) == #"<div class="columns">x</div>"#)
        #expect(Classes.migrated(#"<div class="surface">x</div>"#) == #"<div class="box">x</div>"#)
        #expect(Classes.migrated(#"<div class="flaeche">x</div>"#) == #"<div class="box">x</div>"#)
    }

    @Test func pushBottomPushesByBottom() {
        // Like mt-auto: only the visuals, the reading order stays.
        #expect(style.contains(":is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *):has(> .push-bottom) { display: flex; flex-direction: column; }"))
        #expect(style.contains(".push-bottom { margin-top: auto; }"))
        #expect(AgentContext.systemPrompt.contains(#"class="push-bottom""#))
    }

    @Test func pushMiddleCenteredVertical() {
        // Like my-auto: the element sits in the middle of the space below the title – only the visuals, the reading order stays.
        #expect(style.contains(":is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *):has(> .push-middle) { display: flex; flex-direction: column; }"))
        #expect(style.contains(".push-middle { margin-block: auto; }"))
        #expect(AgentContext.systemPrompt.contains(#"class="push-middle""#))
    }

    @Test func pushRightPushesByRight() {
        // Like ml-auto: the element becomes as wide as its content and moves to the right edge – only the visuals.
        #expect(style.contains(".push-right { display: block; width: fit-content; max-width: 100%; margin-left: auto; }"))
        #expect(AgentContext.systemPrompt.contains(#"class="push-right""#))
    }

    @Test func tablesInFullWidth() {
        #expect(style.contains("table { border-collapse: separate; border-spacing: 0; width: 100%; }"))
    }


    @Test func agentKnowsOnlyTheNewVocabulary() {
        let prompt = AgentContext.systemPrompt
        for new in ["columns", "columns-2-1", "columns-1-2", "box", "push-bottom", "push-middle", "push-right", "slide_type_set"] { #expect(prompt.contains(new), "\(new)") }
        for alt in ["split-50-50", "tiles", "surface\""] { #expect(!prompt.contains(alt), "\(alt)") }
    }
}
