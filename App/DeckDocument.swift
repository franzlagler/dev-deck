import DevDeckCore
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let devDeck = UTType(exportedAs: "com.example.devdeck.deck", conformingTo: .package)
}

/// Set by the Theme picker for the next new deck.
enum GewaehltesTheme { nonisolated(unsafe) static var wert: Theme? }

/// Binds a deck to the macOS document model (open, save, autosave).
struct DeckDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.devDeck]
    static let writableContentTypes: [UTType] = [.devDeck]

    var deck: Deck

    init(deck: Deck = DeckDocument.neuesDeck()) {
        self.deck = deck
    }

    /// New deck with the Theme from the settings. The language is that of the app (ADR 0013); it belongs to the deck and is
    /// chosen on export.
    static func neuesDeck() -> Deck {
        let sprache = Bundle.main.preferredLocalizations.first ?? "de"
        // The Theme from the "Neue Präsentation" picker applies exactly once, afterwards the one from the settings again.
        if let gewaehlt = GewaehltesTheme.wert {
            GewaehltesTheme.wert = nil
            return .neu(sprache: sprache, theme: gewaehlt)
        }
        let kennung = UserDefaults.standard.string(forKey: Einstellung.neuesDeckTheme) ?? ThemeBibliothek.standardKennung
        let theme = ThemeBibliothekSpeicher.theme(kennung) ?? ThemeBibliothek.hell
        return .neu(sprache: sprache, theme: theme)
    }

    init(configuration: ReadConfiguration) throws {
        deck = try Deck(package: configuration.file)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        try deck.package()
    }
}
