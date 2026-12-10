import DevDeckCore
import Foundation
import Observation
import OSLog

private let protokoll = Logger(subsystem: "com.example.devdeck", category: "Themes")

/// The app's Theme library, stored in the app container.
@MainActor
@Observable
final class ThemeBibliothekSpeicher {
    static let shared = ThemeBibliothekSpeicher()

    private(set) var bibliothek = ThemeBibliothek()
    /// Increases when the bundled Themes change in developer mode: The views re-read them (ADR 0060).
    private(set) var aenderungsZaehler = 0

    private let datei = ThemeBibliothekSpeicher.dateiURL

    nonisolated static var dateiURL: URL {
        let ordner = URL.applicationSupportDirectory.appending(path: "DevDeck", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        return ordner.appending(path: "themes.json")
    }

    /// Reads a Theme of the library directly from disk – from any thread
    /// (macOS also creates new documents off the main thread).
    nonisolated static func theme(_ kennung: String) -> Theme? {
        // The default and bundled Themes are not in the file but in the code.
        if ThemeBibliothek.istFest(kennung) { return ThemeBibliothek().theme(kennung) }
        guard let daten = try? Data(contentsOf: dateiURL),
              var theme = try? JSONDecoder().decode(ThemeBibliothek.self, from: daten).theme(kennung) else { return nil }
        // Images sit next to themes.json (ADR 0028).
        theme.bilder = ThemeBildSpeicher.lies(kennung)
        return theme
    }

    init() {
        if let daten = try? Data(contentsOf: datei) {
            do {
                bibliothek = try JSONDecoder().decode(ThemeBibliothek.self, from: daten)
                for theme in bibliothek.themes {
                    bibliothek.setzeGeladeneBilder(ThemeBildSpeicher.lies(theme.kennung), fuer: theme.kennung)
                }
            } catch {
                protokoll.error("Theme-Bibliothek nicht lesbar: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Performs a change and saves. Errors (e.g. changing "Standard") are ignored.
    @discardableResult
    func aendere<T>(_ aenderung: (inout ThemeBibliothek) throws -> T) -> T? {
        do {
            let ergebnis = try aenderung(&bibliothek)
            speichere()
            return ergebnis
        } catch {
            protokoll.notice("Theme-Änderung abgelehnt: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// Developer mode: Saves the change to a bundled Theme as a difference from the original.
    func aendereFest(_ neu: Theme) {
        guard let original = ThemeBibliothek.festeOriginale.first(where: { $0.kennung == neu.kennung }) else { return }
        var a = ThemeUeberschreibungen.aktuell
        a.speichere(neu, original: original)
        Einstellung.speichereThemeAenderungen(a)
        aenderungsZaehler += 1
    }

    /// Developer mode: Restores a bundled Theme to what is in the source code (`nil`: all).
    func setzeFestZurueck(_ kennung: String? = nil) {
        var a = ThemeUeberschreibungen.aktuell
        if let kennung { a.setzeZurueck(kennung) } else { a = ThemeAenderungen() }
        Einstellung.speichereThemeAenderungen(a)
        aenderungsZaehler += 1
    }

    private func speichere() {
        do {
            try JSONEncoder().encode(bibliothek).write(to: datei, options: .atomic)
            try ThemeBildSpeicher.schreibe(bibliothek.themes)
        } catch {
            protokoll.error("Theme-Bibliothek nicht gespeichert: \(error.localizedDescription, privacy: .public)")
        }
    }
}
