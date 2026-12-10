import Foundation
import Testing
@testable import DevDeckCore

/// Help window (Help ▸ Dev Deck Hilfe): chapters and shortcuts as data of the business logic (ADR 0052).
@Suite("Help")
struct HelpTests {
    @Test func threeChapterInThisOrder() {
        #expect(Help.chapter.map(\.id) == ["first-steps", "slideTypes", "shortcuts"])
        #expect(Help.chapter.map(\.title) == ["Erste Schritte", "Folienarten", "Kurzbefehle"])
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
        for forbidden in ["Template", "Master", "SlideType", "Warnung", "Zu prüfen"] {
            #expect(!text.contains(forbidden), "\(forbidden)")
        }
        // Terms of the glossary are included.
        for term in ["Theme", "Befunde", "Hinweis", "Verstoß", "framed", "Folienart"] { #expect(text.contains(term), "\(term)") }
    }

    @Test func exportHasAShortcutLikeInMenu() {
        // The menu has „Exportieren …“ (⇧⌘E); you choose format and kind in the window, not with two shortcuts.
        let export = Help.shortcuts.first { $0.name == "Exportieren" }
        #expect(export?.commands.map(\.name) == ["Exportieren …"])
        #expect(export?.commands.map(\.keys) == ["⇧⌘E"])
    }

    @Test func theKeysOnPresentStandInTheHelp() {
        let section = Help.chapter.flatMap(\.sections).first { $0.heading == "Tasten beim Präsentieren" }
        let text = section?.text ?? ""
        for key in ["SpaceBar", "Pos1", "End", "Esc", "B schaltet", "V startet", "P zeigt", "S die", "Eingabetaste"] {
            #expect(text.contains(key), "\(key)")
        }
    }

    @Test func theRemoteControlStandsInTheHelp() {
        let text = Help.chapter.flatMap { $0.sections.map(\.text) }.joined(separator: " ")
        #expect(text.contains("Fernbedienung") && text.contains("iPhone"))
        #expect(text.contains("Exportieren … (⇧⌘E)"))
    }

    @Test func shortcutsAreUniqueAndCompletely() {
        let groups = Help.shortcuts
        #expect(groups.map(\.name) == ["Folie", "Einfügen", "Inspektor", "Format", "Abspielen", "Exportieren", "Im HTML-Feld", "Hilfe"])
        let all = groups.flatMap(\.commands)
        #expect(Set(all.map(\.name)).count == all.count)
        #expect(Set(all.map(\.keys)).count == all.count, "Ein Kurzbefehl gehört nur einer Aktion")
        for command in all {
            #expect(command.keys.contains("⌘") || command.keys.contains("⌃"), "\(command.name)")
        }
        let by = Dictionary(uniqueKeysWithValues: all.map { ($0.name, $0.keys) })
        #expect(by["Neue Folie …"] == "⌥⌘N")
        #expect(by["Element …"] == "⌥⌘E")
        #expect(by["Präsentieren"] == "⌥⌘P")
        #expect(by["Exportieren …"] == "⇧⌘E")
        #expect(by["Klassen nachschlagen"] == "⌥⌘R")
        #expect(by["Dev Deck Hilfe"] == "⇧⌘/")
    }

    @Test func english() {
        Localization.$overwritten.withValue("en") {
            #expect(Help.chapter.map(\.title) == ["Getting started", "Slide types", "Keyboard shortcuts"])
            #expect(Help.shortcuts.first?.name == "Slide")
        }
    }
}
