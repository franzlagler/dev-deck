import DevDeckCore
import AppKit
import SwiftUI


/// Opens the Theme library: in the deck window as a modal, without a deck as its own window.
struct ThemesManageAction {
    let execute: () -> Void
    func callAsFunction() { execute() }
}

extension EnvironmentValues {
    @Entry var themesManage: ThemesManageAction? = nil
}

/// The Theme library. In the deck window a floating modal of fixed size – almost the full
/// height, but considerably narrower; without an open deck an ordinary window. First a gallery of the Themes,
/// a click opens the editor, "‹ Themes" leads back. Esc goes back in the editor and closes in the gallery.
struct ThemeManagement: View {
    static let windowID = "themes"

    /// Almost the full height, but considerably narrower: about half the width, 720–1100 pt.
    static func size(`for` area: CGSize) -> CGSize {
        CGSize(width: min(max(area.width * 0.55, 720), 1100, area.width - 40), height: area.height - 40)
    }

    /// Floating over the deck window or filling the window.
    let modal: Bool
    let close: () -> Void

    @State private var storage = ThemeLibraryStorage.shared
    /// Opened Theme; `nil` = gallery.
    @State private var opened: String?
    @State private var delete: Theme?
    @State private var rename: Theme?
    @State private var newName = ""
    @FocusState private var focus: Bool
    @AppStorage(Setting.themesUnlocked) private var unlockedStored = false
    private var unlocked: Bool { Setting.developerModePossible && unlockedStored }

    private var theme: Theme? {
        _ = storage.changeCounter
        return opened.flatMap { storage.library.theme($0) }
    }

    var body: some View {
        Group {
            if modal {
                GeometryReader { geo in
                    let size = Self.size(for: geo.size)
                    ZStack {
                        // The dimming is handled by the deck window; a click beside the surface closes it as with a popover.
                        Color.clear
                            .contentShape(.rect)
                            .onTapGesture { close() }
                            .accessibilityHidden(true)
                        area
                            .frame(width: size.width, height: size.height)
                            .background(.background, in: .rect(cornerRadius: 14))
                            .clipShape(.rect(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.separator))
                            .shadow(color: .black.opacity(0.3), radius: 24, y: 8)
                            .accessibilityAddTraits(.isModal)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
            } else {
                area
            }
        }
        .focusable()
        .focusEffectDisabled()
        .focused($focus)
        .onAppear { focus = true }
        .onExitCommand { if opened != nil { opened = nil } else { close() } }
        .confirmationDialog("„\(delete?.name ?? "")“ aus der Bibliothek löschen?",
                            isPresented: Binding(get: { delete != nil }, set: { if !$0 { delete = nil } })) {
            Button("Löschen", role: .destructive) {
                guard let theme = delete else { return }
                storage.change { try $0.delete(theme.identifier) }
                if opened == theme.identifier { opened = nil }
                delete = nil
            }
        } message: {
            Text("Decks, die dieses Theme verwenden, behalten ihre Theme-Kopie und können sie wieder in die Bibliothek übernehmen.")
        }
        .alert("Theme umbenennen", isPresented: Binding(get: { rename != nil }, set: { if !$0 { rename = nil } })) {
            TextField("Name", text: $newName)
            Button("Umbenennen") { renameFor() }
            Button("Abbrechen", role: .cancel) { rename = nil }
        }
    }

    private var area: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if let theme {
                if unlocked, ThemeLibrary.isFixed(theme.identifier) { developerBar(theme) }
                ThemeEditor(theme: binding(for: theme), editable: !ThemeLibrary.isFixed(theme.identifier) || unlocked)
                    .id(theme.identifier)
            } else {
                ThemeGalleryPage(open: { opened = $0.identifier }, rename: beginRename,
                                  delete: { delete = $0 }, duplicate: duplicate)
            }
        }
    }

    /// Developer mode (ADR 0060): The bundled Theme is editable; the changes remain even if the mode is switched off.
    private func developerBar(_ theme: Theme) -> some View {
        HStack(spacing: 12) {
            Label("Entwicklermodus: Änderungen gelten für dieses mitgelieferte Theme", systemImage: "hammer")
                .font(.callout)
            Spacer()
            Button("Änderungen kopieren") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(ThemeOverrides.current.copyText(), forType: .string)
                AccessibilityNotification.Announcement(String(localized: "Kopiert")).post()
            }
            .disabled(ThemeOverrides.current.byIdentifier.isEmpty)
            Button("Auf Original zurücksetzen") { storage.setFixedBack(theme.identifier) }
                .disabled(ThemeOverrides.current.byIdentifier[theme.identifier] == nil)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.orange.opacity(0.12))
    }

    /// Header row instead of title bar: back, title, close.
    private var header: some View {
        ZStack {
            Text(theme?.name ?? String(localized: "Themes"))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            HStack {
                if theme != nil {
                    Button { opened = nil } label: { Label("Themes", systemImage: "chevron.left") }
                        .buttonStyle(.borderless)
                        .help("Zurück zur Übersicht (Esc)")
                }
                Spacer()
                Button("Schließen", systemImage: "xmark") { close() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Schließen")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }


    private func duplicate(_ theme: Theme) {
        if let copy = storage.change({ try $0.duplicate(theme.identifier, name: "\(theme.displayName) Kopie") }) { opened = copy.identifier }
    }

    private func beginRename(_ theme: Theme) {
        guard !ThemeLibrary.isFixed(theme.identifier) else { return }
        newName = theme.name
        rename = theme
    }

    /// Takes over the new name; if empty or unchanged, everything stays as it was.
    private func renameFor() {
        defer { rename = nil }
        guard let theme = rename else { return }
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != theme.name else { return }
        storage.change { try $0.rename(theme.identifier, in: name) }
    }

    /// Every change in the editor is saved immediately in the library (new version).
    private func binding(`for` theme: Theme) -> Binding<Theme> {
        Binding(get: { _ = storage.changeCounter; return storage.library.theme(theme.identifier) ?? theme },
                set: { new in
                    if ThemeLibrary.isFixed(new.identifier) { storage.changeFixed(new) } else { storage.change { try $0.save(new) } }
                })
    }
}

/// Gallery of the Theme library: cards with a large preview, "Mitgeliefert" and "Eigene", plus a card for a new Theme.
private struct ThemeGalleryPage: View {
    let open: (Theme) -> Void
    let rename: (Theme) -> Void
    let delete: (Theme) -> Void
    let duplicate: (Theme) -> Void
    @State private var storage = ThemeLibraryStorage.shared

    private let columns = [GridItem(.adaptive(minimum: 200, maximum: 260), spacing: 20)]

    var body: some View {
        let _ = storage.changeCounter
        let all = storage.library.all
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                section("Mitgeliefert", all.filter { ThemeLibrary.isFixed($0.identifier) }, withNew: false)
                section("Eigene", all.filter { !ThemeLibrary.isFixed($0.identifier) }, withNew: true)
            }
            .padding(24)
        }
    }

    private func section(_ title: LocalizedStringKey, _ themes: [Theme], withNew: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline).foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 20) {
                ForEach(themes, id: \.identifier) { card($0) }
                if withNew { newCard }
            }
        }
    }

    private func card(_ theme: Theme) -> some View {
        let fixed = ThemeLibrary.isFixed(theme.identifier)
        let kind = theme.isDark ? String(localized: "Dunkel") : String(localized: "Hell")
        return Button { open(theme) } label: {
            VStack(alignment: .leading, spacing: 6) {
                ThemePreview(theme: theme, slide: Theme.gallerySlide, media: [:], margin: 0, lowercase: true)
                    .clipShape(.rect(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
                Text(theme.displayName).font(.body.weight(.medium)).lineLimit(1)
                Label(kind, systemImage: fixed ? "lock" : (theme.isDark ? "moon" : "sun.max"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(theme.displayName), \(kind)")
        .accessibilityHint(fixed ? String(localized: "Mitgeliefert. Öffnet das Theme zum Ansehen und Duplizieren.")
                                : String(localized: "Öffnet das Theme zum Bearbeiten."))
        .accessibilityAddTraits(.isButton)
        .contextMenu {
            Button("Öffnen") { open(theme) }
            Button("Umbenennen …") { rename(theme) }.disabled(fixed)
            Button("Duplizieren") { duplicate(theme) }
            Divider()
            Button("Löschen …", role: .destructive) { delete(theme) }.disabled(fixed)
        }
    }

    private var newCard: some View {
        Button {
            if let theme = storage.change({ $0.new(name: String(localized: "Neues Theme")) }) { open(theme) }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .foregroundStyle(.tertiary)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay { Image(systemName: "plus").font(.title2).foregroundStyle(.secondary) }
                Text("Neues Theme").font(.body.weight(.medium)).foregroundStyle(.secondary)
                Text(verbatim: " ").font(.caption).accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Neues Theme")
    }
}

/// Menu Format → Themes verwalten …: in the frontmost deck as a modal, without a deck as a window.
struct ThemesManageCommand: View {
    @Environment(\.openWindow) private var openWindow
    @FocusedValue(\.deckActions) private var actions

    var body: some View {
        Button("Themes verwalten …") {
            if let actions { actions.themesManage() } else { openWindow(id: ThemeManagement.windowID) }
        }
        .keyboardShortcut("t", modifiers: [.command, .option])
    }
}

/// The Theme library as its own window when no deck is open.
struct ThemeWindow: View {
    @Environment(\.dismissWindow) private var closeWindow

    var body: some View {
        ThemeManagement(modal: false) { closeWindow(id: ThemeManagement.windowID) }
    }
}
