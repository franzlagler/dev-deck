import Foundation
import Testing
@testable import DevDeckCore

/// Help window (Help ▸ Dev Deck Hilfe): chapters and shortcuts as data of the business logic (ADR 0052).
@Suite("Help")
struct HelpTests {
    @Test func threeChapterInThisOrder() {
        #expect(Help.chapter.map(\.id) == ["first-steps", "slideTypes", "shortcuts"])
        #expect(Help.chapter.map(\.title) == ["Getting started", "Slide types", "Keyboard shortcuts"])
        #expect(Set(Help.chapter.map(\.symbol)).count == 3)
    }

    @Test func eachTextChapterHasSectionsWithText() {
        for chapter in Help.chapter where chapter.id != "shortcuts" {
            #expect(chapter.sections.count >= 4, "\(chapter.id)")
            for section in chapter.sections {
                #expect(!section.heading.isEmpty && section.text.count > 40, "\(section.heading)")
            }
        }
        // The shortcuts chapter consists of the table.
        #expect(Help.chapter.first { $0.id == "shortcuts" }?.sections.isEmpty == true)
    }

    @Test func theLanguageOfTechnicalLanguage() {
        // Glossary: never „Template“, „Master“, „Folientyp“ and the other words under _Avoid_.
        let text = Help.chapter.flatMap { [$0.title] + $0.sections.flatMap { [$0.heading, $0.text] } }.joined(separator: " ")
        for forbidden in ["Template", "Master", "SlideType", "Warning", "Zu prüfen"] {
            #expect(!text.contains(forbidden), "\(forbidden)")
        }
        // Terms of the glossary are included.
        for term in ["theme", "findings", "notice", "violation", "framed", "slide type"] { #expect(text.lowercased().contains(term), "\(term)") }
    }

    @Test func exportHasAShortcutLikeInMenu() {
        // The menu has „Exportieren …“ (⇧⌘E); you choose format and kind in the window, not with two shortcuts.
        let export = Help.shortcuts.first { $0.name == "Export" }
        #expect(export?.commands.map(\.name) == ["Export …"])
        #expect(export?.commands.map(\.keys) == ["⇧⌘E"])
    }

    @Test func theKeysOnPresentStandInTheHelp() {
        let section = Help.chapter.flatMap(\.sections).first { $0.heading == "Keys while presenting" }
        let text = section?.text ?? ""
        for key in ["space bar", "Home", "End", "Esc", "B blacks out", "V plays", "P shows", "S swaps", "Return"] {
            #expect(text.contains(key), "\(key)")
        }
    }

    @Test func theRemoteControlStandsInTheHelp() {
        let text = Help.chapter.flatMap { $0.sections.map(\.text) }.joined(separator: " ")
        #expect(text.contains("remote control") && text.contains("iPhone"))
        #expect(text.contains("Export … (⇧⌘E)"))
    }

    @Test func shortcutsAreUniqueAndCompletely() {
        let groups = Help.shortcuts
        #expect(groups.map(\.name) == ["Slide", "Insert", "Inspector", "Format", "Play", "Export", "In the HTML field", "Help"])
        let all = groups.flatMap(\.commands)
        #expect(Set(all.map(\.name)).count == all.count)
        #expect(Set(all.map(\.keys)).count == all.count, "Ein Kurzbefehl gehört nur einer Aktion")
        for command in all {
            #expect(command.keys.contains("⌘") || command.keys.contains("⌃"), "\(command.name)")
        }
        let by = Dictionary(uniqueKeysWithValues: all.map { ($0.name, $0.keys) })
        #expect(by["New Slide …"] == "⌥⌘N")
        #expect(by["Element …"] == "⌥⌘E")
        #expect(by["Present"] == "⌥⌘P")
        #expect(by["Export …"] == "⇧⌘E")
        #expect(by["Look Up Classes"] == "⌥⌘R")
        #expect(by["Dev Deck Help"] == "⇧⌘/")
    }

    @Test func english() {
        Localization.$overwritten.withValue("en") {
            #expect(Help.chapter.map(\.title) == ["Getting started", "Slide types", "Keyboard shortcuts"])
            #expect(Help.shortcuts.first?.name == "Slide")
        }
    }
}
