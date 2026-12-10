import DevDeckCore
import SwiftUI

/// What the frontmost deck window offers the menu bar. Every action of the toolbar is also here,
/// with the same shortcut – discoverable, for keyboard and VoiceOver.
struct DeckAktionen {
    var hatFolien: Bool
    var hatZielFolie: Bool
    var kannNachOben: Bool
    var kannNachUnten: Bool
    var inspektorOffen: Bool
    var themeKennung: String

    var exportieren: () -> Void
    var neueFolie: () -> Void
    var folieNachOben: () -> Void
    var folieNachUnten: () -> Void
    var folieLoeschen: () -> Void
    var elementGalerie: () -> Void
    var fuegeEin: (FolienElement) -> Void
    var mediumHinzufuegen: () -> Void
    var waehleTheme: (Theme) -> Void
    var inspektorTeil: InspektorTeil
    var zeigeInspektor: (InspektorTeil) -> Void
    var praesentieren: () -> Void
    var themesVerwalten: () -> Void
}

extension FocusedValues {
    @Entry var deckAktionen: DeckAktionen?
}

/// Menus modeled on Keynote: File ▸ Export, Insert, Slide, Format, View, Play.
struct DeckBefehle: Commands {
    @FocusedValue(\.deckAktionen) private var aktionen

    var body: some Commands {
        CommandGroup(after: .importExport) {
            // Opens the same window as the "Teilen" button in the toolbar: choose format, save or send.
            Button("Exportieren …") { aktionen?.exportieren() }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(!(aktionen?.hatFolien ?? false))
        }

        CommandGroup(after: .sidebar) {
            Menu("Inspektor") {
                ForEach(InspektorTeil.allCases, id: \.self) { teil in
                    Toggle(teil.name, isOn: Binding(get: { aktionen?.inspektorOffen == true && aktionen?.inspektorTeil == teil },
                                                    set: { _ in aktionen?.zeigeInspektor(teil) }))
                        .keyboardShortcut(teil.kurzbefehl, modifiers: [.command, .option])
                }
            }
            .disabled(aktionen == nil)
        }

        CommandMenu("Einfügen") {
            Button("Element …") { aktionen?.elementGalerie() }
                .keyboardShortcut("e", modifiers: [.command, .option])
                .disabled(!(aktionen?.hatZielFolie ?? false))
            Divider()
            ForEach(FolienElement.gruppen, id: \.self) { gruppe in
                Section(FolienElement.gruppenName(gruppe)) {
                    ForEach(FolienElement.allCases.filter { $0.gruppe == gruppe }, id: \.self) { element in
                        elementEintrag(element)
                    }
                }
            }
            Divider()
            Button("Medium hinzufügen …") { aktionen?.mediumHinzufuegen() }
                .disabled(aktionen == nil)
        }

        CommandMenu("Folie") {
            Button("Neue Folie …") { aktionen?.neueFolie() }
                .keyboardShortcut("n", modifiers: [.command, .option])
                .disabled(aktionen == nil)
            Divider()
            Button("Folie nach oben") { aktionen?.folieNachOben() }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                .disabled(!(aktionen?.kannNachOben ?? false))
            Button("Folie nach unten") { aktionen?.folieNachUnten() }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                .disabled(!(aktionen?.kannNachUnten ?? false))
            Divider()
            // Deliberately without a shortcut: ⌘⌫ deletes the line in text fields and must never delete a slide.
            Button("Folie löschen") { aktionen?.folieLoeschen() }
                .disabled(!(aktionen?.hatZielFolie ?? false))
        }

        CommandMenu("Format") {
            ThemeMenueEintraege(aktionen: aktionen)
            Divider()
            ThemesVerwaltenBefehl()
        }

        CommandMenu("Abspielen") {
            Button("Präsentieren") { aktionen?.praesentieren() }
                .keyboardShortcut("p", modifiers: [.command, .option])
                .disabled(!(aktionen?.hatFolien ?? false))
        }
    }

    @ViewBuilder
    private func elementEintrag(_ element: FolienElement) -> some View {
        let titel = element.name + (element.brauchtDialog ? " …" : "")
        if element == .codeBlock {
            Button(titel) { aktionen?.fuegeEin(element) }
                .keyboardShortcut("k", modifiers: [.command, .option])
                .disabled(!(aktionen?.hatZielFolie ?? false))
        } else {
            Button(titel) { aktionen?.fuegeEin(element) }
                .disabled(!(aktionen?.hatZielFolie ?? false))
        }
    }
}

/// Format ▸ Theme: all Themes of the library, the frontmost deck's with a checkmark.
private struct ThemeMenueEintraege: View {
    let aktionen: DeckAktionen?
    @State private var speicher = ThemeBibliothekSpeicher.shared

    var body: some View {
        Menu("Theme") {
            ForEach(speicher.bibliothek.alle, id: \.kennung) { theme in
                Toggle(theme.anzeigename, isOn: Binding(
                    get: { aktionen?.themeKennung == theme.kennung },
                    set: { _ in aktionen?.waehleTheme(theme) }))
            }
        }
        .disabled(aktionen == nil)
    }
}
