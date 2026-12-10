import DevDeckCore
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let devDeck = UTType(exportedAs: "com.example.devdeck.deck", conformingTo: .package)
}

/// Vom Theme-Auswähler für das nächste neue Deck gesetzt.
enum GewaehltesTheme { nonisolated(unsafe) static var wert: Theme? }

/// Bindet ein Deck an das Dokumentmodell von macOS (Öffnen, Speichern, Autosave).
struct DeckDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.devDeck]
    static let writableContentTypes: [UTType] = [.devDeck]

    var deck: Deck

    init(deck: Deck = DeckDocument.neuesDeck()) {
        self.deck = deck
    }

    /// Neues Deck mit dem Theme aus den Einstellungen. Die Sprache ist die der App (ADR 0013); sie gehört zum Deck und wird
    /// beim Export gewählt.
    static func neuesDeck() -> Deck {
        let sprache = Bundle.main.preferredLocalizations.first ?? "de"
        // Das Theme aus der Auswahl „Neue Präsentation“ gilt genau einmal, danach wieder das aus den Einstellungen.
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
