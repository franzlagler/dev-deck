import Foundation

/// A section of a help chapter: heading and text.
public struct HelpSection: Equatable, Sendable {
    public let heading: String
    public let text: String
}

/// A chapter of the help window. The chapter “Keyboard shortcuts” has no sections, it consists of the table.
public struct HelpChapter: Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String
    /// SF Symbol in the chapter list.
    public let symbol: String
    public let sections: [HelpSection]
}

/// A keyboard shortcut: name as in the menu, and the keys.
public struct Shortcut: Equatable, Sendable {
    public let name: String
    public let keys: String
}

public struct ShortcutGroup: Equatable, Sendable {
    public let name: String
    public let commands: [Shortcut]
}

/// Content of Help ▸ Dev Deck Help (ADR 0052): “Getting started”, slide types, “Keyboard shortcuts”. The texts follow the app language.
/// The shortcuts appear here a second time alongside the app's menus; if one changes, it changes here too.
public enum Help {
    private static func t(_ text: String) -> String { Localization.display(text) }
    private static func section(_ heading: String, _ text: String) -> HelpSection {
        HelpSection(heading: t(heading), text: t(text))
    }

    public static var chapter: [HelpChapter] {
        [
            HelpChapter(id: "first-steps", title: t("Getting started"), symbol: "sparkles", sections: [
                section("Create a slide",
                          "Slide ▸ New Slide … (⌥⌘N) opens the layouts: Title slide, Agenda, Section, Statement, Full screen and Blank. Every new slide has a title; it is the slide’s heading."),
                section("Insert content",
                          "Insert ▸ Element … (⌥⌘E) puts lists, images, tables, code blocks, charts and building blocks into the slide’s HTML. The HTML field stays the place where you edit everything."),
                section("Choose a theme",
                          "Format ▸ Manage Themes … (⌥⌘T). A theme sets colors, fonts, sizes, borders and the layout of the framed slides. The slides themselves contain no colors."),
                section("Check findings",
                          "The “Findings” inspector (⌥⌘1) shows what is still open for accessibility. A violation is proven. The app cannot judge a notice with certainty: check it yourself."),
                section("Present and share",
                          "Play ▸ Present (⌥⌘P) starts the talk. Under File ▸ Export … (⇧⌘E) you choose HTML or PDF: HTML is accessible, PDF is not."),
                section("Keys while presenting",
                          "Next with → , Page Down or the space bar, back with ← or Page Up. Home jumps to the first, End to the last slide. A number followed by the Return key jumps to that slide. B blacks out the screen, V plays or pauses videos, P shows the presenter view, and with two screens S swaps the screens. Esc ends the talk."),
                section("Remote control",
                          "Turn on the remote control under Settings ▸ Presenting. While presenting, Dev Deck shows a QR code and a PIN; your iPhone then controls next, back and ending the talk, which takes effect after a short countdown."),
                section("Work with Claude",
                          "Under Settings ▸ Agent turn on “Use the agent”, choose Claude Code or Claude Desktop and follow the steps. There you also set what Claude may do: read only, edit, or also delete slides. Help ▸ Set up agent… opens this page of the settings."),
            ]),
            HelpChapter(id: "slideTypes", title: t("Slide types"), symbol: "rectangle.on.rectangle", sections: [
                section("Framed slides",
                          "The theme sets title slide, agenda, section, statement and full screen: alignment, size, background and numbers. A single slide can differ from this in the “Format” tab (⌥⌘3); whatever differs from the theme is marked and can be reset. The HTML contains only the content. Layout classes such as columns or push-bottom have no effect there."),
                section("Agenda",
                          "Each item in the list has a main text and can have a subline: <li>Main text<p>Subline</p></li>. The layout creates every item with a subline. Delete it where you don't need it; without sublines the main text gets larger."),
                section("Free slides",
                          "Blank is a free slide. You design it with classes: columns (columns), pushing (push-…), building blocks and charts. The theme only provides colors, borders and sizes."),
                section("The slide type",
                          "It is a property of the slide and is not in the HTML. You set it when you create the slide with the layout; an agent can change it later."),
                section("Classes and rules",
                          "Help ▸ Look Up Classes shows every class with a diagram. Help ▸ Look Up Rules explains the accessibility rules."),
            ]),
            HelpChapter(id: "shortcuts", title: t("Keyboard shortcuts"), symbol: "command", sections: []),
        ]
    }

    public static var shortcuts: [ShortcutGroup] {
        func group(_ name: String, _ commands: [(String, String)]) -> ShortcutGroup {
            ShortcutGroup(name: t(name), commands: commands.map { Shortcut(name: t($0.0), keys: $0.1) })
        }
        return [
            group("Slide", [("New Slide …", "⌥⌘N"), ("Move slide up", "⌥⌘↑"), ("Move slide down", "⌥⌘↓")]),
            group("Insert", [("Element …", "⌥⌘E"), ("Code block", "⌥⌘K")]),
            group("Inspector", [("Findings", "⌥⌘1"), ("Notes", "⌥⌘2"), ("Format", "⌥⌘3"), ("Media", "⌥⌘4")]),
            group("Format", [("Manage Themes …", "⌥⌘T")]),
            group("Play", [("Present", "⌥⌘P")]),
            group("Export", [("Export …", "⇧⌘E")]),
            group("In the HTML field", [("Indent HTML", "⌃⌘I"), ("Code step back", "⌥⌘←"), ("Code step forward", "⌥⌘→")]),
            group("Help", [("Dev Deck Help", "⇧⌘/"), ("Look Up Classes", "⌥⌘R")]),
        ]
    }
}
