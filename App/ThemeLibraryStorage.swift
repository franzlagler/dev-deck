import DevDeckCore
import Foundation
import Observation
import OSLog

private let logger = Logger(subsystem: "com.example.devdeck", category: "Themes")

/// The app's Theme library, stored in the app container.
@MainActor
@Observable
final class ThemeLibraryStorage {
    static let shared = ThemeLibraryStorage()

    private(set) var library = ThemeLibrary()
    /// Increases when the bundled Themes change in developer mode: The views re-read them (ADR 0060).
    private(set) var changeCounter = 0

    private let file = ThemeLibraryStorage.fileURL

    nonisolated static var fileURL: URL {
        let folder = URL.applicationSupportDirectory.appending(path: "DevDeck", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "themes.json")
    }

    /// Reads a Theme of the library directly from disk – from any thread
    /// (macOS also creates new documents off the main thread).
    nonisolated static func theme(_ identifier: String) -> Theme? {
        // The default and bundled Themes are not in the file but in the code.
        if ThemeLibrary.isFixed(identifier) { return ThemeLibrary().theme(identifier) }
        guard let data = try? Data(contentsOf: fileURL),
              var theme = try? JSONDecoder().decode(ThemeLibrary.self, from: data).theme(identifier) else { return nil }
        // Images sit next to themes.json (ADR 0028).
        theme.images = ThemeImageStorage.read(identifier)
        return theme
    }

    init() {
        if let data = try? Data(contentsOf: file) {
            do {
                library = try JSONDecoder().decode(ThemeLibrary.self, from: data)
                for theme in library.themes {
                    library.setLoadedImages(ThemeImageStorage.read(theme.identifier), for: theme.identifier)
                }
            } catch {
                logger.error("Theme-Bibliothek nicht lesbar: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Performs a change and saves. Errors (e.g. changing "Standard") are ignored.
    @discardableResult
    func change<T>(_ change: (inout ThemeLibrary) throws -> T) -> T? {
        do {
            let result = try change(&library)
            save()
            return result
        } catch {
            logger.notice("Theme-Änderung abgelehnt: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// Developer mode: Saves the change to a bundled Theme as a difference from the original.
    func changeFixed(_ new: Theme) {
        guard let original = ThemeLibrary.fixedOriginals.first(where: { $0.identifier == new.identifier }) else { return }
        var a = ThemeOverrides.current
        a.save(new, original: original)
        Setting.saveThemeChanges(a)
        changeCounter += 1
    }

    /// Developer mode: Restores a bundled Theme to what is in the source code (`nil`: all).
    func setFixedBack(_ identifier: String? = nil) {
        var a = ThemeOverrides.current
        if let identifier { a.setBack(identifier) } else { a = ThemeChanges() }
        Setting.saveThemeChanges(a)
        changeCounter += 1
    }

    private func save() {
        do {
            try JSONEncoder().encode(library).write(to: file, options: .atomic)
            try ThemeImageStorage.write(library.themes)
        } catch {
            logger.error("Theme-Bibliothek nicht gespeichert: \(error.localizedDescription, privacy: .public)")
        }
    }
}
