import DevDeckCore
import Foundation
import Observation
import OSLog

private let protokoll = Logger(subsystem: "com.example.devdeck", category: "Themes")

/// Die Theme-Bibliothek der App, gespeichert im App-Container.
@MainActor
@Observable
final class ThemeBibliothekSpeicher {
    static let shared = ThemeBibliothekSpeicher()

    private(set) var bibliothek = ThemeBibliothek()
    /// Steigt, wenn sich die mitgelieferten Themes im Entwicklermodus ändern: Die Ansichten lesen sie neu (ADR 0060).
    private(set) var aenderungsZaehler = 0

    private let datei = ThemeBibliothekSpeicher.dateiURL

    nonisolated static var dateiURL: URL {
        let ordner = URL.applicationSupportDirectory.appending(path: "DevDeck", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        return ordner.appending(path: "themes.json")
    }

    /// Liest ein Theme der Bibliothek direkt von der Platte – von jedem Thread aus
    /// (macOS legt neue Dokumente auch abseits des Hauptthreads an).
    nonisolated static func theme(_ kennung: String) -> Theme? {
        // Standard und mitgelieferte Themes stehen nicht in der Datei, sondern im Code.
        if ThemeBibliothek.istFest(kennung) { return ThemeBibliothek().theme(kennung) }
        guard let daten = try? Data(contentsOf: dateiURL),
              var theme = try? JSONDecoder().decode(ThemeBibliothek.self, from: daten).theme(kennung) else { return nil }
        // Bilder liegen neben themes.json (ADR 0028).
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

    /// Führt eine Änderung aus und speichert. Fehler (z. B. „Standard“ ändern) werden ignoriert.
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

    /// Entwicklermodus: Speichert die Änderung an einem mitgelieferten Theme als Unterschied zum Original.
    func aendereFest(_ neu: Theme) {
        guard let original = ThemeBibliothek.festeOriginale.first(where: { $0.kennung == neu.kennung }) else { return }
        var a = ThemeUeberschreibungen.aktuell
        a.speichere(neu, original: original)
        Einstellung.speichereThemeAenderungen(a)
        aenderungsZaehler += 1
    }

    /// Entwicklermodus: Ein mitgeliefertes Theme wieder so, wie es im Quelltext steht (`nil`: alle).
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
