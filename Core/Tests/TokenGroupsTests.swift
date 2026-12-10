import Foundation
import Testing
@testable import DevDeckCore

/// Groups in the Theme editor, each with sample slides of its own: the preview shows only what concerns the group.
@Suite("Groups of the tokens")
struct TokenGroupsTests {
    @Test func orderAndNames() {
        #expect(TokenGroup.allCases.map(\.name) == ["Colors", "Font", "Sizes", "Spacing", "Boxes", "Charts and tables", "Code"])
    }

    @Test func eachGroupHasTokens() {
        for group in TokenGroup.allCases {
            #expect(!group.tokens.isEmpty, "\(group)")
        }
        // Every token belongs to exactly one group.
        #expect(TokenGroup.allCases.flatMap(\.tokens).map(\.name).sorted() == TokenSchema.tokens.map(\.name).sorted())
    }

    @Test func linesCornersAndCalloutsBelongToBoxes() {
        for name in ["color-border", "color-box-border", "border-width", "radius", "radius-small", "color-info", "color-error-surface"] {
            #expect(TokenSchema.token(name)?.group == .boxes, "\(name)")
        }
        #expect(TokenSchema.token("color-text-muted")?.group == .colors)
    }

    // The spacings show schemas instead of slides (see `AbstaendeAnzeigeTests`).
    @Test(arguments: TokenGroup.allCases.filter { $0 != .spacing })
    func masterSlidesWithoutFindings(_ group: TokenGroup) {
        #expect(!group.masterSlides.isEmpty)
        for slide in group.masterSlides {
            #expect(Rules.standard.check(slide).isEmpty, "\(group): \(slide.id)")
            #expect(slide.slideTitle != nil, "\(group): \(slide.id)")
            #expect(CodeSteps.error(in: slide).isEmpty)
        }
        let ids = group.masterSlides.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func masterSlidesShowWhatTheGroupConcerns() {
        func html(_ g: TokenGroup) -> String { g.masterSlides.map(\.html).joined() }
        // Sizes: one slide with all seven steps as a class, in real size one below the other.
        for step in SizeStep.allCases { #expect(html(.sizes).contains(#"class="\#(step.className)"#) || html(.sizes).contains("\(step.className) "), "\(step)") }
        for variant in ["info", "success", "warning", "error"] { #expect(html(.boxes).contains(#"class="callout-\#(variant)""#)) }
        #expect(html(.code).contains(#"<code class="language-swift">"#))
        #expect(html(.colors).contains("<mark>") && html(.colors).contains("<a "))
        #expect(html(.boxes).contains(#"class="flow-horizontal""#) && html(.boxes).contains("<li><mark>") && html(.boxes).contains("<pre>"))
        // Boxes and callouts on slides of their own so that both stay large enough.
        #expect(TokenGroup.boxes.masterSlides.count == 2)
        // Font: a single slide on which all three fonts can be seen in use.
        let font = TokenGroup.font.masterSlides
        #expect(font.map(\.id) == ["font"])
    }

    /// A slide like one from a talk, on which all three fonts and the heading settings can be seen.
    @Test func fontSlideShowsAllRolesInUse() throws {
        let slide = try #require(TokenGroup.font.masterSlides.first)
        let html = slide.html
        // Heading with subtitle; the title wraps, otherwise the line height of the headings would never be visible.
        #expect(html.contains("<hgroup>") && html.contains("<h2>"))
        #expect(try #require(slide.slideTitle).count > 60)
        // Text: paragraph with a bold word, inline code and link, plus a list and the secondary text of the source.
        #expect(html.contains("<strong>") && html.contains("<a ") && html.contains("<code>withTaskGroup</code>"))
        #expect(html.contains("<ul>") && html.contains(#"<p class="muted size-sm">"#))
        // Code: a block with the characters that distinguish fonts.
        #expect(html.contains(#"<pre><code class="language-swift">"#) && html.contains("0 O · 1 l I → { }"))
        // No card or column surface of its own any more: everything sits in one column.
        #expect(!html.contains(#"class="box""#) && !html.contains(#"class="columns""#))
    }

    @Test func fontSettingsStandInThreeSections() {
        let sections = TokenGroup.font.sections
        #expect(sections.map(\.title) == ["Fonts", "Headings", "Text"])
        #expect(sections.map { $0.tokens.map(\.name) } == [
            ["font-body", "font-heading", "font-code"],
            ["font-weight-heading", "letter-spacing-heading", "line-height-heading"],
            ["line-height-text"],
        ])
        let en = Localization.$overwritten.withValue("en") { TokenGroup.font.sections.map(\.title) }
        #expect(en == ["Fonts", "Headings", "Text"])
    }

    @Test func masterSlidesAreCalm() {
        // Content centered in a wrapper: columns do not sit directly below the title and do not stretch to the full height.
        // The spacing slides have a wrapper of their own: it fills exactly the area inside the slide margin.
        for group in TokenGroup.allCases where group != .spacing {
            for slide in group.masterSlides where slide.slideType == .standard {
                #expect(slide.html.contains(TokenGroup.centered), "\(slide.id)")
            }
        }
        // No visible title that merely repeats the group name; colors are shown by the heading color. The size slides have real titles,
        // because the title itself shows a step; the spacing slides too, because they show a real slide.
        for group in [TokenGroup.boxes, .code] {
            for slide in group.masterSlides {
                #expect(slide.html.hasPrefix(#"<h2 class="visually-hidden">"#), "\(slide.id)")
            }
        }
        #expect(TokenGroup.colors.masterSlides[0].html.contains("<hgroup>\n  <h2>"))
    }
}
