import Foundation
import Testing
@testable import DevDeckCore

/// Every message and every name of the business logic that appears in the UI has an English version (ADR 0013).
/// Generates the texts once in German and once in English: identical means the translation is missing.
@Suite("English texts of the business logic")
struct EnglishTextsTests {
    /// Words that are the same in English.
    private let identical: Set<String> = ["Standard", "Statement", "Section", "Agenda", "Normal", "Diagonal", "Text", "Video", "Info", "1.", "01", "–", "2XL", "3XL", "4XL", "Code", "Callout", "Callouts", "Hyperlinks", "Matrix", "App", "Web", "I.", "A.", "Sm", "Md", "Lg", "XL", "Element …", "Format", "Layout"]

    private func texts(_ generate: () -> [String]) -> (de: [String], en: [String]) {
        let de = Localization.$overwritten.withValue("de") { generate() }
        let en = Localization.$overwritten.withValue("en") { generate() }
        return (de, en)
    }

    private func check(_ generate: () -> [String], sourceLocation: SourceLocation = #_sourceLocation) {
        let (de, en) = texts(generate)
        #expect(!de.isEmpty && de.count == en.count, sourceLocation: sourceLocation)
        for (d, e) in zip(de, en) where !identical.contains(d) {
            #expect(d != e, "keine Übersetzung: \(d)", sourceLocation: sourceLocation)
        }
    }

    @Test func sample() {
        Localization.$overwritten.withValue("en") {
            #expect(SlidesElement.table.name == "Table")
            #expect(SlideLayout.titleSlide.name == "Title slide")
            #expect(Rules.standard.check(Slide(id: "a", html: "<h2>T</h2><table><tr><td>1</td></tr></table>")).map(\.message)
                    == ["Table without header cells. Mark column or row headers with <th>.",
                        "Table without a name. Add a <caption> or an aria-label so screen readers say what it is about."])
            #expect(CodeSteps.error(in: Slide(id: "a", html: #"<pre><code data-steps="x">a</code></pre>"#)).first?.message
                    == "Code block 1: “x” is not a valid step specification. Example: 2 | 3-5 | 7, 9")
        }
        Localization.$overwritten.withValue("de") { #expect(SlidesElement.table.name == "Tabelle") }
    }

    @Test func findingsTheSlides() {
        let slides = [
            Slide(id: "a", html: "<p>ohne Titel</p>"),
            Slide(id: "b", html: "<h2>A</h2><h2>B</h2>"),
            Slide(id: "c", html: #"<h2>T</h2><h4>x</h4><img src="a.png"><img src="b.png" alt=" "><svg></svg><p lang="??">x</p>"#),
            Slide(id: "d", html: #"<h2>T</h2><a href="x"></a><a href="x">hier</a><a href="https://a.b">https://a.b</a><table><tr><td>1</td></tr></table>"#),
            Slide(id: "e", html: #"<h2>T</h2><marquee>x</marquee><style>@keyframes a {}</style><p style="animation: a 1s">x</p><p style="color: #ff0000">x</p>"#),
            Slide(id: "f", html: #"<img class="background" src="media/a.png" alt=""><h2>T</h2>"#, background: .image("a.png")),
            Slide(id: "g", html: "<h2>T</h2>", background: .color("blue")),
            Slide(id: "h", html: "<h2>T</h2>", background: .color("#777777")),
            Slide(id: "i", html: "<h2>T</h2>", background: .gradient("#ffffff", "#000000")),
            Slide(id: "k", html: #"<h2>T</h2><div class="callout-warning"><p>ohne</p></div>"#),
            Slide(id: "l", html: #"<div class="section"><h2>T</h2></div>"#),
            Slide(id: "m", html: "<h2>T</h2><div>Text im Div</div>Lose Zeile<p>a<br><br>b</p>"),
            Slide(id: "j", html: #"<h2>T</h2><video src="media/a.mp4" autoplay></video><video src="media/b.mp4" controls muted></video>"#),
        ]
        check {
            Rules.standard.check(Deck(language: "de", slides: slides)).map(\.message)
                + Rules.standard.check(Deck(language: "", slides: [])).map(\.message)
                + Rules.standard.check(Deck(language: "x y", slides: [])).map(\.message)
        }
    }

    @Test func findingsOfTheThemes() {
        var theme = Theme(name: "T", values: ["color-text-muted": "#bbbbbb"],
                          design: ["section-kicker-color": "accent", "subtitle-color": "accent", "title-background": "color",
                                       "section-background": "color", "statement-background": "color"])
        theme.backgrounds = ["title-background": .color("#0b5cad"), "section-background": .color("#777777"),
                               "statement-background": .color("blue")]
        check { Rules.standard.check(Deck(language: "de", slides: [], theme: theme)).map(\.message) }
        // Reasons for the contrast pairs: the subtitle in accent on the area of the title slide, plus the Dachzeile and the agenda.
        let withPairs = Theme(name: "T", design: ["subtitle-color": "accent", "title-background": "surface", "section-kicker-color": "accent",
                                                       "agenda-number-color": "accent"])
        check { withPairs.contrastPairs.compactMap(\.reasonText) }
    }

    @Test func referencesMediaAndSteps() {
        check {
            [ReferenceErrors(slideID: "a", reference: "media/x.png").message,
             MediaError.nameEmpty.localizedDescription, MediaError.nameAssigned("a.png").localizedDescription]
                + ["1 | | 2", "x", "3-1", "1-2-3"].compactMap { specification in
                    do { _ = try CodeSteps.read(specification); return nil } catch let f as CodeSteps.Failure { return f.message } catch { return nil }
                }
                + CodeSteps.error(in: Slide(id: "a", html: #"<pre><code data-steps="x">a</code></pre>"#)).map(\.message)
        }
    }

    @Test func announceOnPresent() {
        let deck = Deck(language: "de", slides: [Slide(id: "a", html: #"<h2>A</h2><pre><code data-steps="1">a</code></pre>"#)])
        check {
            var v = Talk(deck: deck)
            let first = v.announcement
            v.next()
            return [first, v.announcement, Talk(deck: Deck(language: "de", slides: [])).announcement]
        }
    }

    @Test func checkTheTokens() {
        check {
            [TokenSchema.token("color-text")!.check("blue"), TokenSchema.token("font-body")!.check(""),
             TokenSchema.token("font-body")!.check("a;b"), TokenSchema.token("size-scale")!.check("7"),
             TokenSchema.token("size-base")!.check("groß"), TokenSchema.token("size-base")!.check("10px"),
             TokenSchema.token("font-weight-heading")!.check("750"), TokenSchema.token("letter-spacing-heading")!.check("1em"),
             TokenSchema.token("line-height-text")!.check("3"), TokenSchema.token("border-width")!.check("20px"),
             TokenSchema.token("space-slide")!.check("300px")].compactMap { $0 }
        }
    }

    @Test func masterSlidesOfTheThemeEditor() {
        // The preview in the Theme editor follows the app language – sample slides of the groups and of the Vorlagen.
        func slides() -> [Slide] {
            TokenGroup.allCases.flatMap(\.masterSlides) + DesignSchema.ranges.map { DesignSchema.sampleSlide(for: $0) }
        }
        let de = Localization.$overwritten.withValue("de") { slides() }
        let en = Localization.$overwritten.withValue("en") { slides() }
        for (d, e) in zip(de, en) { #expect(d.html != e.html, "\(d.id)") }
        let english = en.map(\.html).joined()
        for german in ["Quelle", "Teil 2", "Lädt alle", "Abbruch", "Überblick", "Fragen"] {
            #expect(!english.contains(german), "\(german)")
        }
    }

    @Test func names() {
        check {
            var names: [String] = SlidesElement.allCases.flatMap { [$0.name, $0.description] + ($0.hint.map { [$0] } ?? []) }
            names += SlidesElement.groups.map(SlidesElement.groupsName)
            names += SlideLayout.allCases.map(\.name)
            names += SlideType.allCases.map(\.name)
            names += Help.chapter.flatMap { [$0.title] + $0.sections.flatMap { [$0.heading, $0.text] } }
            names += Help.shortcuts.flatMap { [$0.name] + $0.commands.map(\.name) }
            names += DesignSchema.ranges.map(DesignSchema.rangeName)
            names += DesignSchema.options.map(\.title)
            names += DesignSchema.options.flatMap { $0.selection.map(\.title) }
            names += TokenSchema.tokens.map(\.descriptionText).filter { !$0.isEmpty }
            names += TokenSchema.tokens.map(\.editorTitle)
            names += TokenGroup.allCases.flatMap(\.sections).flatMap { [$0.title, $0.footnote].compactMap { $0 } }
            names += TokenSchema.tokens.map(\.titleText)
            names += TypoScale.ratios.map(\.name)
            names += TokenGroup.allCases.map(\.name)
            names += CalloutVariant.allCases.map(\.name)
            names += Classes.catalog.flatMap { [$0.group, $0.description] }
            names += RemoteControl.texts.keys.sorted().compactMap { RemoteControl.texts[$0] }
            names += Background.Direction.allCases.map(\.name)
            names += Background.Display.allCases.map(\.name)
            names += Background.suggestions(for: .standard).map(\.name)
            return names
        }
    }

    @Test func backgroundInTheme() {
        let title = Slide(id: "t", html: #"<div class="title-slide"><h2>T</h2></div>"#)
        check {
            [Theme.standard.backgroundName(for: title), Theme.standard.backgroundName(for: Slide(id: "s", html: "<h2>S</h2>")),
             Theme(name: "T", design: ["title-background": "gradient"]).backgroundName(for: title),
             Theme(name: "T", design: ["title-background": "image"]).backgroundName(for: title)]
        }
    }
}
