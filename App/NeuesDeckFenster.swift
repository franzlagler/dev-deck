import AppKit
import DevDeckCore
import SwiftUI

/// Öffnet das Auswahlfenster „Neue Präsentation“ von überall (auch aus dem Menü ⌘N, ADR 0068).
@MainActor
final class NeuesDeckAuswahl {
    static let shared = NeuesDeckAuswahl()
    var oeffne: (() -> Void)?
}

@MainActor @Observable
final class StartZustand {
    static let shared = StartZustand()
    var fertig = false
    private init() {
        NotificationCenter.default.addObserver(forName: NSApplication.didFinishLaunchingNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { StartZustand.shared.fertig = true }
        }
    }
}

/// Menüeinträge „Neu …“ (⌘N), „Öffnen …“ und „Benutzte Präsentationen“ anstelle der Standardeinträge des Dokumentmodells.
struct NeuBefehle: Commands {
    /// Der Dokument-Controller darf erst nach dem Start berührt werden – sonst kommt SwiftUI mit seinem eigenen nicht zurecht.
    @State private var gestartet = StartZustand.shared
    @Environment(\.openWindow) private var oeffneFenster

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Neu …") { oeffneFenster(id: NeuesDeckFenster.fensterID) }
                .keyboardShortcut("n")
            Button("Öffnen …") { NSDocumentController.shared.openDocument(nil) }
                .keyboardShortcut("o")
                .disabled(!gestartet.fertig)
            Menu("Benutzte Präsentationen") {
                ForEach(gestartet.fertig ? NSDocumentController.shared.recentDocumentURLs : [], id: \.self) { url in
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
        if !flag { MainActor.assumeIsolated { NeuesDeckAuswahl.shared.oeffne?() } }
        return false
    }
}

/// Theme-Auswahl für eine neue Präsentation: dieselben Karten wie in der Theme-Bibliothek.
struct NeuesDeckFenster: View {
    static let fensterID = "neues-deck"
    @State private var speicher = ThemeBibliothekSpeicher.shared
    @Environment(\.dismissWindow) private var schliesse
    @Environment(\.openWindow) private var oeffneFenster

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Neue Präsentation").font(.title2).accessibilityAddTraits(.isHeader)
            Text("Wähle ein Theme für die neue Präsentation.").foregroundStyle(.secondary)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 16)], spacing: 16) {
                    ForEach(speicher.bibliothek.alle, id: \.kennung) { theme in
                        ThemeKarte(theme: theme, ausgewaehlt: false, hinweis: nil) { erstelle(mit: theme) }
                    }
                }
                .padding(2)
            }
            Divider()
            HStack {
                Button("Öffnen …") {
                    schliesse(id: Self.fensterID)
                    NSDocumentController.shared.openDocument(nil)
                }
                Spacer()
                Button("Abbrechen") { schliesse(id: Self.fensterID) }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .onAppear {
            NeuesDeckAuswahl.shared.oeffne = { oeffneFenster(id: Self.fensterID) }
        }
    }

    private func erstelle(mit theme: Theme) {
        GewaehltesTheme.wert = theme
        schliesse(id: Self.fensterID)
        NSDocumentController.shared.newDocument(nil)
    }
}
