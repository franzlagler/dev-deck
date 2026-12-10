import DevDeckCore
import SwiftUI

/// Theme picker in the deck window's toolbar: opens a gallery with previews.
/// Editing happens only in the settings.
struct ThemeMenu: View {
    @Binding var deck: Deck
    @State private var open = false

    var body: some View {
        Button {
            open.toggle()
        } label: {
            Label("Theme: \(deck.theme.displayName)", systemImage: "paintpalette")
        }
        .help("Theme: \(deck.theme.displayName)")
        .accessibilityLabel("Theme wählen, aktuell \(deck.theme.displayName)")
        .popover(isPresented: $open, arrowEdge: .bottom) {
            ThemeGallery(deck: $deck) { open = false }
        }
    }
}

/// Gallery of all library Themes as small previews, with the name below.
struct ThemeGallery: View {
    @Binding var deck: Deck
    let close: () -> Void
    @State private var storage = ThemeLibraryStorage.shared
    @Environment(\.openWindow) private var openWindow
    @Environment(\.themesManage) private var themesManage

    private var status: ThemeStatus { storage.library.status(of: deck.theme) }

    /// Library Themes, plus the deck's Theme if it is not in the library.
    private var themes: [Theme] {
        storage.library.all + (status == .notInLibrary ? [deck.theme] : [])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Theme").font(.headline)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 16)], spacing: 16) {
                    ForEach(themes, id: \.identifier) { theme in
                        ThemeCard(theme: theme, selected: theme.identifier == deck.theme.identifier,
                                   hint: hint(for: theme)) {
                            if let fromLibrary = storage.library.theme(theme.identifier) {
                                deck.theme = fromLibrary
                            }
                        }
                    }
                }
                .padding(2)
            }
            .frame(maxHeight: 420)

            Divider()
            HStack {
                if case .updateAvailable(let new) = status {
                    Button("Theme-Update übernehmen") { deck.theme = new }
                }
                if status == .notInLibrary {
                    Button("In die Bibliothek übernehmen") {
                        let theme = deck.theme
                        storage.change { $0.adopt(theme) }
                    }
                }
                Spacer()
                Button("Themes verwalten …") {
                    close()
                    if let themesManage { themesManage() } else { openWindow(id: ThemeManagement.windowID) }
                }
            }
        }
        .padding(16)
        .frame(width: 680)
    }

    private func hint(`for` theme: Theme) -> String? {
        guard theme.identifier == deck.theme.identifier else { return nil }
        switch status {
        case .current: return nil
        case .updateAvailable: return String(localized: "Update verfügbar")
        case .notInLibrary: return String(localized: "Nicht in der Bibliothek")
        }
    }
}

/// A card in the gallery: preview of the gallery slide, with the name below.
struct ThemeCard: View {
    let theme: Theme
    let selected: Bool
    let hint: String?
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 6) {
                ThemePreview(theme: theme, slide: Theme.gallerySlide, media: [:], margin: 0, lowercase: true)
                    .allowsHitTesting(false)
                    .clipShape(.rect(cornerRadius: 6))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(selected ? Color.accentColor : Color.secondary.opacity(0.3),
                                          lineWidth: selected ? 3 : 1)
                    }
                HStack(spacing: 4) {
                    if selected {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint)
                    }
                    Text(theme.displayName).lineLimit(1)
                    Spacer()
                    if let hint {
                        Text(hint).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Theme \(theme.displayName)")
        .accessibilityValue([selected ? "ausgewählt" : nil, hint].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Narrow bar at the top of the deck window when something concerns the Theme.
struct ThemeHintBar: View {
    @Binding var deck: Deck
    let contrastFindings: [Finding]
    @State private var storage = ThemeLibraryStorage.shared
    @Environment(\.openWindow) private var openWindow
    @Environment(\.themesManage) private var themesManage

    var body: some View {
        let status = storage.library.status(of: deck.theme)
        VStack(spacing: 0) {
            if case .updateAvailable(let new) = status {
                line(String(localized: "Für das Theme „\(deck.theme.displayName)“ ist ein Update verfügbar."),
                      symbol: "arrow.triangle.2.circlepath", button: String(localized: "Übernehmen")) { deck.theme = new }
            }
            if status == .notInLibrary {
                line(String(localized: "Das Theme „\(deck.theme.displayName)“ ist nicht in deiner Bibliothek."),
                      symbol: "questionmark.folder", button: String(localized: "In die Bibliothek übernehmen")) {
                    let theme = deck.theme
                    storage.change { $0.adopt(theme) }
                }
            }
            if !contrastFindings.isEmpty {
                line(contrastFindings.count == 1 ? String(localized: "Das Theme hat ein Kontrastproblem.") : String(localized: "Das Theme hat \(contrastFindings.count) Kontrastprobleme."),
                      symbol: "exclamationmark.triangle.fill", button: String(localized: "In den Themes beheben")) {
                    if let themesManage { themesManage() } else { openWindow(id: ThemeManagement.windowID) }
                }
                    .help(contrastFindings.map(\.message).joined(separator: "\n"))
            }
        }
    }

    private func line(_ text: String, symbol: String, button: String, action: @escaping () -> Void) -> some View {
        HStack {
            Label(text, systemImage: symbol)
                .symbolRenderingMode(.multicolor)
            Spacer()
            Button(button, action: action)
        }
        .font(.callout)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityElement(children: .contain)
    }
}
