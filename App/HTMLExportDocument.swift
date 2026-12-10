import DevDeckCore
import SwiftUI
import UniformTypeIdentifiers

/// The HTML export as a folder for the save dialog.
struct HTMLExportDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.folder]
    static let writableContentTypes: [UTType] = [.folder]

    let deck: Deck

    init(deck: Deck) { self.deck = deck }

    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnsupportedScheme)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        Self.folder(for: deck)
    }

    /// The export as a folder – also for "Kopie senden".
    static func folder(`for` deck: Deck) -> FileWrapper {
        // Translate paths like "medien/logo.png" into nested folders.
        var root: [String: Any] = [:]
        for (path, data) in HTMLExport.files(for: deck, author: Setting.authorName) {
            let parts = path.split(separator: "/").map(String.init)
            if parts.count == 1 {
                root[parts[0]] = data
            } else {
                var folder = root[parts[0]] as? [String: Data] ?? [:]
                folder[parts.dropFirst().joined(separator: "/")] = data
                root[parts[0]] = folder
            }
        }
        var children: [String: FileWrapper] = [:]
        for (name, content) in root {
            if let data = content as? Data {
                children[name] = FileWrapper(regularFileWithContents: data)
            } else if let folder = content as? [String: Data] {
                children[name] = FileWrapper(directoryWithFileWrappers: folder.mapValues { FileWrapper(regularFileWithContents: $0) })
            }
        }
        return FileWrapper(directoryWithFileWrappers: children)
    }
}
