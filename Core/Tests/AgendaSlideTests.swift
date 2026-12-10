import Foundation
import Testing
@testable import DevDeckCore

/// The agenda is a framed slide: Slide type instead of a class in the HTML, layout and numbers are set by the Theme (ADR 0047).
@Suite("Agenda as a framed slide")
struct AgendaSlideTests {
    private let deck = Deck(language: "de", slides: [])
    private func css(_ values: [String: String] = [:]) -> String { Design.css(for: Theme(name: "T", design: values)) }

    @Test func slideTypeAgenda() {
        #expect(SlideType.allCases == [.standard, .titleSlide, .agenda, .section, .statement, .fullscreen])
        #expect(SlideType.agenda.className == nil)
        #expect(SlideType.agenda.name == "Agenda")
        // “Standard” is called “Free” in the UI: there the HTML decides (ADR 0047).
        #expect(SlideType.standard.name == "Free")
        Localization.$overwritten.withValue("en") { #expect(SlideType.standard.name == "Free") }
    }

    @Test func layoutPutsAAgendaSlideAn() {
        #expect(SlideLayout.agenda.slideType == .agenda)
        var d = deck
        let id = d.newSlide(by: nil, layout: .agenda)
        #expect(d.slides.first { $0.id == id }?.slideType == .agenda)
        // The HTML is content only: title and a simple list, without a class.
        let html = SlideLayout.agenda.html(in: deck)
        #expect(html.contains("<ol>") && !html.contains(#"class="agenda""#))
    }

    @Test func theScaffoldMarksTheList() {
        let slide = Slide(id: "a", html: "<h2>Agenda</h2>\n<ol>\n  <li>Eins</li>\n</ol>", slideType: .agenda)
        let html = SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide]))
        #expect(html.contains(#"<ol class="agenda" role="list">"#))
        // On a free slide the same list stays an ordinary list.
        let free = Slide(id: "b", html: "<h2>Liste</h2>\n<ol>\n  <li>Eins</li>\n</ol>")
        #expect(!SlidesScaffold.document(for: free, in: Deck(language: "de", slides: [free])).contains(#"class="agenda""#))
    }

    @Test func olderAgendaWithClassNameIsForSlideType() {
        let (html, kind) = SlideType.adopt(from: #"<h2>Agenda</h2><ol class="agenda"><li>Eins</li></ol>"#)
        #expect(kind == .agenda)
        #expect(html == "<h2>Agenda</h2><ol><li>Eins</li></ol>")
        #expect(Slide(id: "a", html: #"<h2>Agenda</h2><ol class="agenda"><li>Eins</li></ol>"#).effectiveSlideType == .agenda)
        // An ordinary list stays free.
        #expect(SlideType.adopt(from: "<h2>T</h2><ol><li>x</li></ol>").kind == nil)
    }

    @Test func subtitleJePointIsOptional() {
        let html = "<h2>Agenda</h2>\n<ol>\n  <li>Introduction<p>Goals and scope</p></li>\n  <li>Architektur</li>\n</ol>"
        let slide = Slide(id: "a", html: html, slideType: .agenda)
        #expect(Rules.standard.check(slide).isEmpty)
        // The subline sits muted below the main text, in the second column.
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains(".agenda > li > p { grid-column: 2; margin: 0; color: var(--color-text-muted); }"))
    }

    @Test func verticalIsTheStandard() {
        let option = DesignSchema.option("agenda-direction")
        #expect(option?.range == "Agenda")
        #expect(option?.selection.map(\.value) == ["vertical", "horizontal"])
        #expect(option?.defaultValue == "vertical")
        #expect(!css().contains("repeat(auto-fit"))
        // Vertical: number to the left of the text.
        #expect(SlidesScaffold.slidesStyle.contains(".agenda > li { counter-increment: agenda; display: grid; grid-template-columns: max-content 1fr;"))
    }

    @Test func horizontalWithLargeNumberLinks() {
        let style = css(["agenda-direction": "horizontal", "agenda-number-size": "xl"])
        // All entries equally wide, the column gap, left-aligned; too many wrap onto the next line.
        #expect(style.contains(".agenda { display: flex; flex-direction: row; flex-wrap: wrap; gap: var(--space-gap);"))
        #expect(!style.contains("auto-fit") && !style.contains("auto-fill"))
        // The number determines the size: title and subtitle are fractions of it and grow and shrink with it.
        #expect(style.contains("font-size: calc(var(--size-xl) * 0.6);"))
        #expect(style.contains(".agenda > li::before { grid-row: 1; align-self: center; font-size: 3.2em; line-height: 0.75; min-width: 1em; }"))
        // With a subtitle the number spans both lines, a lone title is centered on the number.
        #expect(style.contains(".agenda > li:has(> p)::before { grid-row: 1 / span 2; }"))
        // Each entry sits on one line, is never truncated, and the title is bold.
        #expect(style.contains(".agenda > li { align-items: center; white-space: nowrap; font-weight: 700; }"))
        #expect(!style.contains("overflow: hidden"))
        #expect(style.contains(".agenda > li > p { font-size: 0.8em; font-weight: 400; }"))
        // The number sits to the left of title and subtitle, not above them.
        #expect(!style.contains("flex-direction: column"))
    }

    @Test func structureNumberLinksIsTheStandard() throws {
        let option = try #require(DesignSchema.option("agenda-horizontal-layout"))
        #expect(option.range == "Agenda" && option.defaultValue == "side")
        #expect(option.selection.map(\.value) == ["side", "top"])
        let style = css(["agenda-direction": "horizontal"])
        #expect(style.contains(".agenda > li::before { grid-row: 1; align-self: center;"))
    }

    @Test func structureNumberUpPlacesTheNumberOverTitleAndSubtitle() {
        let style = css(["agenda-direction": "horizontal", "agenda-horizontal-layout": "top"])
        #expect(style.contains(".agenda > li { grid-template-columns: minmax(0, 1fr); row-gap: 0.15em; }"))
        #expect(style.contains(".agenda > li::before { grid-row: auto; grid-column: 1; font-size: 2.2em; line-height: 1; }"))
        #expect(style.contains(".agenda > li > p { grid-column: 1; font-size: 0.8em; font-weight: 400; }"))
        // Here too the number sets the size.
        #expect(style.contains("calc(var(--size-lg) * 0.6)"))
        #expect(!style.contains("span 2"))
    }

    @Test func structureAppliesOnlyHorizontal() {
        let style = css(["agenda-direction": "vertical", "agenda-horizontal-layout": "top"])
        #expect(!style.contains("minmax(0, 1fr); row-gap"))
        #expect(!style.contains("auto-fill"))
    }

    @Test func widthByContentIsTheStandard() throws {
        let option = try #require(DesignSchema.option("agenda-horizontal-width"))
        #expect(option.range == "Agenda" && option.defaultValue == "content")
        #expect(option.selection.map(\.value) == ["content", "equal"])
        // Each entry as wide as its text, the same gap everywhere; too many wrap.
        #expect(css(["agenda-direction": "horizontal"]).contains(".agenda { display: flex; flex-direction: row; flex-wrap: wrap; gap: var(--space-gap);"))
    }

    @Test func widthEqualTakesTheLongestEntry() {
        let style = css(["agenda-direction": "horizontal", "agenda-horizontal-width": "equal"])
        #expect(style.contains(".agenda { display: grid; grid-auto-flow: column; grid-auto-columns: 1fr; width: max-content; max-width: 100%; gap: var(--space-gap);"))
        #expect(!style.contains("flex-wrap"))
    }

    @Test func widthAppliesOnlyHorizontal() {
        let style = css(["agenda-direction": "vertical", "agenda-horizontal-width": "equal"])
        #expect(!style.contains("grid-auto-columns"))
    }

    @Test func horizontalScalesWithTheNumberSize() {
        #expect(css(["agenda-direction": "horizontal", "agenda-number-size": "md"]).contains("calc(var(--size-md) * 0.6)"))
        #expect(css(["agenda-direction": "horizontal", "agenda-number-size": "xl"]).contains("calc(var(--size-xl) * 0.6)"))
    }

    /// Vertical and horizontal have the same entry: bold title, normal subtitle, large number on the left spanning both lines.
    @Test func verticalAndHorizontalHaveSameEntry() {
        for direction in ["vertical", "horizontal"] {
            let style = css(["agenda-direction": direction])
            #expect(style.contains("font-size: calc(var(--size-lg) * 0.6);"), "\(direction)")
            #expect(style.contains("align-items: center;"), "\(direction)")
            #expect(style.contains("font-weight: 700; }"), "\(direction)")
            #expect(style.contains(".agenda > li::before { grid-row: 1; align-self: center; font-size: 3.2em; line-height: 0.75; min-width: 1em; }"), "\(direction)")
            #expect(style.contains(".agenda > li:has(> p)::before { grid-row: 1 / span 2; }"), "\(direction)")
            #expect(style.contains(".agenda > li > p { font-size: 0.8em; font-weight: 400; }"), "\(direction)")
        }
        // Only horizontally do the entries sit on one line, side by side.
        #expect(!css(["agenda-direction": "vertical"]).contains("white-space: nowrap"))
        #expect(css(["agenda-direction": "horizontal"]).contains("white-space: nowrap"))
    }

    /// If no entry has a subtitle, the title is larger (1.5 times); the number keeps its size.
    @Test func withoutSubtitleIsTheTitleLarger() {
        for direction in ["vertical", "horizontal"] {
            let style = css(["agenda-direction": direction])
            #expect(style.contains(".agenda:not(:has(> li > p)) { font-size: calc(var(--size-lg) * 0.9); }"), "\(direction)")
            #expect(style.contains(".agenda:not(:has(> li > p)) > li::before { font-size: 2.1em; }"), "\(direction)")
        }
        let up = css(["agenda-direction": "horizontal", "agenda-horizontal-layout": "top"])
        #expect(up.contains(".agenda:not(:has(> li > p)) > li::before { font-size: 1.5em; }"))
    }

    @Test func smallerStepMakesAlsoTheTextSmaller() {
        // The text is a fraction of the number's size step: a smaller step shrinks everything, not just the number.
        #expect(css(["agenda-number-size": "sm"]).contains("calc(var(--size-sm) * 0.6)"))
        #expect(css(["agenda-number-size": "md"]).contains("calc(var(--size-md) * 0.6)"))
        #expect(css(["agenda-number-size": "xl"]).contains("calc(var(--size-xl) * 0.6)"))
    }

    @Test func numberFormats() {
        // Roman numerals (I., II.) no longer exist; a stored value falls back to the standard numbering.
        #expect(DesignSchema.option("agenda-numbers")?.selection.map(\.value) == ["decimal", "leading-zero", "alpha", "dash", "custom"])
        #expect(Theme(name: "T", design: ["agenda-numbers": "roman"]).design("agenda-numbers") == "decimal")
        #expect(css(["agenda-numbers": "alpha"]).contains(#"content: counter(agenda, upper-alpha) "." / """#))
        #expect(css(["agenda-numbers": "leading-zero"]).contains(#"content: counter(agenda, decimal-leading-zero) / """#))
        // Custom format: {n} is the number, everything else stays as it is.
        let own = css(["agenda-numbers": "custom", "agenda-marker": "No. {n}"])
        #expect(own.contains(#"content: "No. " counter(agenda) / """#))
        #expect(css(["agenda-numbers": "custom", "agenda-marker": "{n} /"]).contains(#"content: counter(agenda) " /" / """#))
        // Without {n}, a fixed character as before.
        #expect(css(["agenda-numbers": "custom", "agenda-marker": "▸"]).contains(#"content: "▸" / """#))
    }

    @Test func ownFormatIsChecked() {
        func marker(_ value: String) -> String { Theme(name: "T", design: ["agenda-marker": value]).design("agenda-marker") }
        #expect(marker("No. {n}") == "No. {n}")
        #expect(marker("// {n}") == "// {n}")
        for invalid in ["", "{x}", "{n", "n}", #"x" } body { color: red"#, "a\\b", "<b>", "a;b", "a\nb", String(repeating: "a", count: 13)] {
            #expect(marker(invalid) == "→", "\(invalid)")
        }
    }

    @Test func fontTheMarker() {
        #expect(DesignSchema.option("agenda-number-font")?.selection.map(\.value) == ["text", "heading", "code"])
        #expect(css(["agenda-number-font": "heading"]).contains("font-family: var(--font-heading);"))
        #expect(css(["agenda-number-font": "code"]).contains("font-family: var(--font-code);"))
        #expect(css(["agenda-number-font": "text"]).contains("font-family: inherit;"))
    }

    @Test func sizeOfNumber() {
        let option = DesignSchema.option("agenda-number-size")
        // Larger than XL, the number is too big for a slide.
        #expect(option?.selection.map(\.value) == ["sm", "md", "lg", "xl"])
        #expect(option?.defaultValue == "lg")
        #expect(css(["agenda-number-size": "xl"]).contains(".agenda { font-size: calc(var(--size-xl) * 0.6); gap: var(--space-block); }"))
        // An older Theme with 2XL gets XL, not the default size.
        #expect(Theme(name: "T", design: ["agenda-number-size": "2xl"]).design("agenda-number-size") == "xl")
    }

    @Test func themesWithoutNewOptionsSeeFromLikeBefore() {
        // Older Themes know neither direction nor size: vertical and the previous size apply.
        let alt = Theme(name: "T", design: ["agenda-numbers": "leading-zero", "agenda-number-color": "accent"])
        #expect(alt.design("agenda-direction") == "vertical")
        #expect(alt.design("agenda-number-size") == "lg")
    }

    @Test func guidesBelongInTheTabCharts() {
        #expect(DesignSchema.option("chart-grid") != nil)
        #expect(!DesignSchema.rangesInLayouts.contains("Charts"))
        #expect(DesignSchema.rangesInLayouts.contains("Agenda"))
    }

    @Test func agendaStandsInPickerAnSecondPlace() {
        #expect(DesignSchema.rangesInLayouts.first == "Title slide")
        #expect(DesignSchema.rangesInLayouts.dropFirst().first == "Agenda")
    }

    /// Width of an entry: the longer of title (bold, slightly wider) and subtitle (0.8 as large).
    private func widths(_ html: String) -> [Double] {
        HTMLFragment(html).elements("li").map { li in
            let subtitle = li.descendants("p").first?.normalizedText ?? ""
            let title = li.normalizedText.replacingOccurrences(of: subtitle, with: "")
            return max(Double(title.count) * 1.1, Double(subtitle.count) * 0.8)
        }
    }

    @Test func sampleSlideShowsAtByContentClearlyDifferentWidths() {
        let widths = widths(DesignSchema.sampleSlide(for: "Agenda").html)
        #expect(widths.count == 4)
        #expect(widths.max()! / widths.min()! >= 2.5)
    }

    @Test func sampleSlideShowsAtEqualWideSimilarLongEntries() {
        let widths = widths(DesignSchema.sampleSlide(for: "Agenda", agendaEqualWide: true).html)
        #expect(widths.count == 4)
        #expect(widths.max()! / widths.min()! <= 1.25)
        // The setting does not change other areas.
        #expect(DesignSchema.sampleSlide(for: "Statement", agendaEqualWide: true) == DesignSchema.sampleSlide(for: "Statement"))
    }

    @Test func sampleSlideWithoutSubtitleShowsOnlyTitle() {
        for equal in [false, true] {
            let html = DesignSchema.sampleSlide(for: "Agenda", agendaEqualWide: equal, agendaWithSubtitle: false).html
            #expect(!html.contains("<li><p>") && HTMLFragment(html).elements("li").allSatisfy { $0.descendants("p").isEmpty }, "gleich \(equal)")
            let widths = HTMLFragment(html).elements("li").map { Double($0.normalizedText.count) * 1.1 }
            #expect(widths.count == 4)
            // Even without a subtitle, “By content” and “Equal width” differ in the length of the entries.
            if equal { #expect(widths.max()! / widths.min()! <= 1.25) } else { #expect(widths.max()! / widths.min()! >= 2.5) }
        }
    }

    @Test func sampleSlideWithSubtitleStaysLikeBefore() {
        #expect(DesignSchema.sampleSlide(for: "Agenda", agendaWithSubtitle: true) == DesignSchema.sampleSlide(for: "Agenda"))
        #expect(DesignSchema.sampleSlide(for: "Agenda").html.contains("<p>"))
    }
}
