import DevDeckCore
import SwiftUI
import UniformTypeIdentifiers

/// The HTML export as a folder for the save dialog.
struct HTMLExportDokument: FileDocument {
    static let readableContentTypes: [UTType] = [.folder]
    static let writableContentTypes: [UTType] = [.folder]

    let deck: Deck

    init(deck: Deck) { self.deck = deck }

    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnsupportedScheme)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        Self.ordner(fuer: deck)
    }

    /// The export as a folder – also for "Kopie senden".
    static func ordner(fuer deck: Deck) -> FileWrapper {
        // Translate paths like "medien/logo.png" into nested folders.
        var wurzel: [String: Any] = [:]
        for (pfad, daten) in HTMLExport.dateien(fuer: deck, autor: Einstellung.autorName) {
            let teile = pfad.split(separator: "/").map(String.init)
            if teile.count == 1 {
                wurzel[teile[0]] = daten
            } else {
                var ordner = wurzel[teile[0]] as? [String: Data] ?? [:]
                ordner[teile.dropFirst().joined(separator: "/")] = daten
                wurzel[teile[0]] = ordner
            }
        }
        var kinder: [String: FileWrapper] = [:]
        for (name, inhalt) in wurzel {
            if let daten = inhalt as? Data {
                kinder[name] = FileWrapper(regularFileWithContents: daten)
            } else if let ordner = inhalt as? [String: Data] {
                kinder[name] = FileWrapper(directoryWithFileWrappers: ordner.mapValues { FileWrapper(regularFileWithContents: $0) })
            }
        }
        return FileWrapper(directoryWithFileWrappers: kinder)
    }
}
