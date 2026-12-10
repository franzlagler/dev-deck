import DevDeckCore
import SwiftUI

/// Was das vorderste Deck-Fenster der Menüleiste anbietet. Jede Aktion der Werkzeugleiste steht auch hier,
/// mit demselben Kurzbefehl – auffindbar, für Tastatur und VoiceOver.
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

/// Menüs nach dem Vorbild von Keynote: Ablage ▸ Exportieren, Einfügen, Folie, Format, Darstellung, Abspielen.
struct DeckBefehle: Commands {
    @FocusedValue(\.deckAktionen) private var aktionen

    var body: some Commands {
        CommandGroup(after: .importExport) {
            // Öffnet dasselbe Fenster wie der Knopf „Teilen“ in der Werkzeugleiste: Format wählen, sichern oder senden.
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
            // Bewusst ohne Kurzbefehl: ⌘⌫ löscht in Textfeldern die Zeile und darf nie eine Folie löschen.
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

/// Format ▸ Theme: alle Themes der Bibliothek, das des vordersten Decks mit Häkchen.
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
