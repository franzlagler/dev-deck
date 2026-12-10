import AppKit
import DevDeckCore
import SwiftUI

/// Opens the "Neue Präsentation" chooser window from anywhere (including the menu ⌘N, ADR 0068).
@MainActor
final class NewDeckSelection {
    static let shared = NewDeckSelection()
    var open: (() -> Void)?
}

@MainActor @Observable
final class StartState {
    static let shared = StartState()
    var done = false
    private init() {
        NotificationCenter.default.addObserver(forName: NSApplication.didFinishLaunchingNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { StartState.shared.done = true }
        }
    }
}

/// Menu items "Neu …" (⌘N), "Öffnen …" and "Benutzte Präsentationen" in place of the document model's standard items.
struct NewCommands: Commands {
    /// The document controller may only be touched after launch – otherwise SwiftUI cannot cope with its own.
    @State private var started = StartState.shared
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Neu …") { openWindow(id: NewDeckWindow.windowID) }
                .keyboardShortcut("n")
            Button("Öffnen …") { NSDocumentController.shared.openDocument(nil) }
                .keyboardShortcut("o")
                .disabled(!started.done)
            Menu("Benutzte Präsentationen") {
                ForEach(started.done ? NSDocumentController.shared.recentDocumentURLs : [], id: \.self) { url in
                    Button(url.deletingPathExtension().lastPathComponent) {
                        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, _ in }
                    }
                }
                Divider()
                Button("Menü löschen") { NSDocumentController.shared.clearRecentDocuments(nil) }
            }
        }
    }
}

final class DevDeckAppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { MainActor.assumeIsolated { NewDeckSelection.shared.open?() } }
        return false
    }
}

/// Theme picker for a new presentation: the same cards as in the Theme library.
struct NewDeckWindow: View {
    static let windowID = "new-deck"
    @State private var storage = ThemeLibraryStorage.shared
    @Environment(\.dismissWindow) private var close
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Neue Präsentation").font(.title2).accessibilityAddTraits(.isHeader)
            Text("Wähle ein Theme für die neue Präsentation.").foregroundStyle(.secondary)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 16)], spacing: 16) {
                    ForEach(storage.library.all, id: \.identifier) { theme in
                        ThemeCard(theme: theme, selected: false, hint: nil) { create(with: theme) }
                    }
                }
                .padding(2)
            }
            Divider()
            HStack {
                Button("Öffnen …") {
                    close(id: Self.windowID)
                    NSDocumentController.shared.openDocument(nil)
                }
                Spacer()
                Button("Abbrechen") { close(id: Self.windowID) }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .onAppear {
            NewDeckSelection.shared.open = { openWindow(id: Self.windowID) }
        }
    }

    private func create(with theme: Theme) {
        ChosenTheme.value = theme
        close(id: Self.windowID)
        NSDocumentController.shared.newDocument(nil)
    }
}
