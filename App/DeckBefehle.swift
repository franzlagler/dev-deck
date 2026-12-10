import DevDeckCore
import SwiftUI

/// What the frontmost deck window offers the menu bar. Every action of the toolbar is also here,
/// with the same shortcut – discoverable, for keyboard and VoiceOver.
struct DeckActions {
    var hasSlides: Bool
    var hasTargetSlide: Bool
    var canByUp: Bool
    var canByBottom: Bool
    var inspectorOpen: Bool
    var themeIdentifier: String

    var export: () -> Void
    var newSlide: () -> Void
    var slideByUp: () -> Void
    var slideByBottom: () -> Void
    var slideDelete: () -> Void
    var elementGallery: () -> Void
    var addA: (SlidesElement) -> Void
    var mediumAdd: () -> Void
    var selectTheme: (Theme) -> Void
    var inspectorPart: InspectorPart
    var showInspector: (InspectorPart) -> Void
    var present: () -> Void
    var themesManage: () -> Void
}

extension FocusedValues {
    @Entry var deckActions: DeckActions?
}

/// Menus modeled on Keynote: File ▸ Export, Insert, Slide, Format, View, Play.
struct DeckCommands: Commands {
    @FocusedValue(\.deckActions) private var actions

    var body: some Commands {
        CommandGroup(after: .importExport) {
            // Opens the same window as the "Teilen" button in the toolbar: choose format, save or send.
            Button("Export …") { actions?.export() }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(!(actions?.hasSlides ?? false))
        }

        CommandGroup(after: .sidebar) {
            Menu("Inspector") {
                ForEach(InspectorPart.allCases, id: \.self) { part in
                    Toggle(part.name, isOn: Binding(get: { actions?.inspectorOpen == true && actions?.inspectorPart == part },
                                                    set: { _ in actions?.showInspector(part) }))
                        .keyboardShortcut(part.shortcut, modifiers: [.command, .option])
                }
            }
            .disabled(actions == nil)
        }

        CommandMenu("Insert") {
            Button("Element …") { actions?.elementGallery() }
                .keyboardShortcut("e", modifiers: [.command, .option])
                .disabled(!(actions?.hasTargetSlide ?? false))
            Divider()
            ForEach(SlidesElement.groups, id: \.self) { group in
                Section(SlidesElement.groupsName(group)) {
                    ForEach(SlidesElement.allCases.filter { $0.group == group }, id: \.self) { element in
                        elementEntry(element)
                    }
                }
            }
            Divider()
            Button("Add Media …") { actions?.mediumAdd() }
                .disabled(actions == nil)
        }

        CommandMenu("Slide") {
            Button("New Slide …") { actions?.newSlide() }
                .keyboardShortcut("n", modifiers: [.command, .option])
                .disabled(actions == nil)
            Divider()
            Button("Move Slide Up") { actions?.slideByUp() }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                .disabled(!(actions?.canByUp ?? false))
            Button("Move Slide Down") { actions?.slideByBottom() }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                .disabled(!(actions?.canByBottom ?? false))
            Divider()
            // Deliberately without a shortcut: ⌘⌫ deletes the line in text fields and must never delete a slide.
            Button("Delete Slide") { actions?.slideDelete() }
                .disabled(!(actions?.hasTargetSlide ?? false))
        }

        CommandMenu("Format") {
            ThemeMenuEntries(actions: actions)
            Divider()
            ThemesManageCommand()
        }

        CommandMenu("Play") {
            Button("Present") { actions?.present() }
                .keyboardShortcut("p", modifiers: [.command, .option])
                .disabled(!(actions?.hasSlides ?? false))
        }
    }

    @ViewBuilder
    private func elementEntry(_ element: SlidesElement) -> some View {
        let title = element.name + (element.needsDialog ? " …" : "")
        if element == .codeBlock {
            Button(title) { actions?.addA(element) }
                .keyboardShortcut("k", modifiers: [.command, .option])
                .disabled(!(actions?.hasTargetSlide ?? false))
        } else {
            Button(title) { actions?.addA(element) }
                .disabled(!(actions?.hasTargetSlide ?? false))
        }
    }
}

/// Format ▸ Theme: all Themes of the library, the frontmost deck's with a checkmark.
private struct ThemeMenuEntries: View {
    let actions: DeckActions?
    @State private var storage = ThemeLibraryStorage.shared

    var body: some View {
        Menu("Theme") {
            ForEach(storage.library.all, id: \.identifier) { theme in
                Toggle(theme.displayName, isOn: Binding(
                    get: { actions?.themeIdentifier == theme.identifier },
                    set: { _ in actions?.selectTheme(theme) }))
            }
        }
        .disabled(actions == nil)
    }
}
