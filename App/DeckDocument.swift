import DevDeckCore
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let devDeck = UTType(exportedAs: "com.example.devdeck.deck", conformingTo: .package)
}

/// Set by the Theme picker for the next new deck.
enum ChosenTheme { nonisolated(unsafe) static var value: Theme? }

/// Binds a deck to the macOS document model (open, save, autosave).
struct DeckDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.devDeck]
    static let writableContentTypes: [UTType] = [.devDeck]

    var deck: Deck

    init(deck: Deck = DeckDocument.newDeck()) {
        self.deck = deck
    }

    /// New deck with the Theme from the settings. The language is that of the app (ADR 0013); it belongs to the deck and is
    /// chosen on export.
    static func newDeck() -> Deck {
        let language = Bundle.main.preferredLocalizations.first ?? "de"
        // The Theme from the "Neue Präsentation" picker applies exactly once, afterwards the one from the settings again.
        if let selected = ChosenTheme.value {
            ChosenTheme.value = nil
            return .new(language: language, theme: selected)
        }
        let identifier = UserDefaults.standard.string(forKey: Setting.newDeckTheme) ?? ThemeLibrary.standardIdentifier
        let theme = ThemeLibraryStorage.theme(identifier) ?? ThemeLibrary.light
        return .new(language: language, theme: theme)
    }

    init(configuration: ReadConfiguration) throws {
        deck = try Deck(package: configuration.file)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        try deck.package()
    }
}
