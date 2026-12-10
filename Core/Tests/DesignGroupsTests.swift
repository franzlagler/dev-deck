import Foundation
import Testing
@testable import DevDeckCore

/// The options of an area are in groups in the Theme editor: Layout, Text, Background – or for the agenda arrangement
/// and bullets.
@Suite("Design groups")
struct DesignGroupsTests {
    private func groups(_ range: String) -> [String: [String]] {
        Dictionary(uniqueKeysWithValues: DesignSchema.groups(in: range).map { ($0.identifier, $0.options.map(\.name)) })
    }

    @Test func titleSlideHasLayoutTextAndBackground() {
        #expect(DesignSchema.groups(in: "Title slide").map(\.identifier) == ["layout", "text", "background"])
        let g = groups("Title slide")
        #expect(g["layout"] == ["title-align", "title-valign"])
        #expect(g["text"] == ["title-size", "title-weight", "subtitle-color", "subtitle-font"])
        #expect(g["background"]?.first == "title-background")
    }

    @Test func agendaHasArrangementAndBullet() {
        #expect(DesignSchema.groups(in: "Agenda").map(\.identifier) == ["arrangement", "character", "background"])
        let g = groups("Agenda")
        #expect(g["arrangement"] == ["agenda-direction", "agenda-horizontal-layout", "agenda-horizontal-width"])
        #expect(g["character"] == ["agenda-numbers", "agenda-marker", "agenda-number-size", "agenda-number-color", "agenda-number-font"])
    }

    @Test func sectionAndStatement() {
        let section = groups("Section")
        #expect(section["layout"] == ["section-align", "section-valign"])
        #expect(section["text"] == ["section-size", "section-weight", "section-kicker-color", "section-kicker-font"])
        #expect(groups("Statement")["layout"] == ["statement-align"])
        #expect(groups("Statement")["text"] == ["statement-size"])
    }

    @Test func eachOptionStandsInExactlyAGroup() {
        for range in DesignSchema.ranges {
            let fromGroups = DesignSchema.groups(in: range).flatMap(\.options).map(\.name)
            let all = DesignSchema.options(in: range).map(\.name)
            #expect(Set(fromGroups) == Set(all) && fromGroups.count == all.count, "\(range)")
        }
    }

    @Test func groupsHaveNamesInBothLanguages() {
        #expect(DesignSchema.groups(in: "Agenda").map(\.title) == ["Arrangement", "Markers", "Background"])
        let en = Localization.$overwritten.withValue("en") { DesignSchema.groups(in: "Title slide").map(\.title) }
        #expect(en == ["Layout", "Text", "Background"])
    }

    @Test func verticalPositionIsCalledNotMoreVertical() {
        #expect(DesignSchema.option("title-valign")?.label == "Vertical position")
        #expect(DesignSchema.option("section-valign")?.label == "Vertical position")
    }
}

/// Color and gradient exist for every slide type, an image only for title slide and Section.
@Suite("Background per slide type")
struct BackgroundJeSlideTypeTests {
    private func css(_ values: [String: String], _ backgrounds: [String: Background] = [:]) -> String {
        var t = Theme(name: "T", design: values)
        t.backgrounds = backgrounds
        return Design.css(for: t)
    }

    @Test func agendaHasColorAndGradient() throws {
        let option = try #require(DesignSchema.option("agenda-background"))
        #expect(option.range == "Agenda" && option.defaultValue == "color")
        #expect(DesignSchema.groups(in: "Agenda").last?.options.first?.name == "agenda-background")
    }

    @Test func agendaStandsOnItsBackground() {
        let style = css(["agenda-background": "gradient"], ["agenda-background": .gradient("var(--color-heading)", "var(--color-accent)")])
        #expect(style.contains("section[aria-roledescription]:has(.agenda) { background: linear-gradient("))
    }

    @Test func agendaOnAccentColorTakesLightFont() {
        let style = css(["agenda-background": "color"], ["agenda-background": .color("var(--color-accent)")])
        #expect(style.contains("section[aria-roledescription]:has(.agenda) { background: var(--color-accent); color: var(--color-on-accent);"))
        #expect(style.contains("section[aria-roledescription]:has(.agenda) h2 { color: var(--color-on-accent); }"))
    }

    @Test func standardAgendaStaysOnTheSlide() {
        #expect(Theme.standard.ownBackground("agenda-background") == .color("var(--color-background)"))
    }

    @Test func contrastTheAgendaIsChecked() {
        let pairs = Design.contrastPairs(for: Theme(name: "T", design: ["agenda-background": "color"]))
        #expect(pairs.contains { ($0.reason ?? "").hasPrefix("Agenda: Background") })
    }
}
