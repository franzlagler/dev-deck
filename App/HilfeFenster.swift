import DevDeckCore
import SwiftUI

/// Help ▸ Dev Deck Hilfe (⇧⌘/): chapters on the left, their content on the right – Erste Schritte, Folienarten, Kurzbefehle (ADR 0052).
/// Built like the class and rules pages: list on the left, content on the right.
struct HelpWindow: View {
    static let windowID = "help"

    @State private var chapter = Help.chapter.first?.id ?? ""

    var body: some View {
        NavigationSplitView {
            List(selection: $chapter) {
                ForEach(Help.chapter) { k in
                    Label(k.title, systemImage: k.symbol).tag(k.id)
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
        } detail: {
            ScrollView {
                if let current = Help.chapter.first(where: { $0.id == chapter }) {
                    VStack(alignment: .leading, spacing: 18) {
                        if current.id == "shortcuts" {
                            ShortcutsList()
                        } else {
                            ForEach(current.sections, id: \.heading) { section in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(section.heading).font(.headline).accessibilityAddTraits(.isHeader)
                                    Text(section.text).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: 640, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .navigationTitle(Help.chapter.first(where: { $0.id == chapter })?.title ?? String(localized: "Dev Deck Hilfe"))
        }
    }
}

/// The shortcuts by group: name on the left, keys on the right. VoiceOver reads name and keys together per row.
private struct ShortcutsList: View {
    var body: some View {
        ForEach(Help.shortcuts, id: \.name) { group in
            VStack(alignment: .leading, spacing: 6) {
                Text(group.name).font(.headline).accessibilityAddTraits(.isHeader)
                ForEach(group.commands, id: \.name) { command in
                    HStack {
                        Text(command.name)
                        Spacer()
                        Text(command.keys).font(.body.monospaced()).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    Divider()
                }
            }
        }
    }
}

/// The entries of the Help menu: Help, then the two reference works, then the agent setup.
struct HelpCommands: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("Dev Deck Hilfe") { openWindow(id: HelpWindow.windowID) }
            .keyboardShortcut("/", modifiers: [.command, .shift])
        Divider()
        ClassesReferenceCommand()
        RulesReferenceCommand()
        Divider()
        Button("Agent einrichten …") {
            SettingsTarget.shared.page = .agent
            openSettings()
        }
    }
}
