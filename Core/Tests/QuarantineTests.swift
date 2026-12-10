import Foundation
import Testing
@testable import DevDeckCore

/// A file copied out of the sandbox carries the quarantine flag; macOS then does not launch it (ADR 0058).
@Suite("Quarantine of the helper program")
struct QuarantineTests {
    private func tempFile() throws -> String {
        let path = NSTemporaryDirectory() + "q-\(UUID().uuidString)"
        try Data("x".utf8).write(to: URL(fileURLWithPath: path))
        return path
    }

    @Test func fileWithoutMarkerIsFree() throws {
        let path = try tempFile()
        defer { try? FileManager.default.removeItem(atPath: path) }
        #expect(!Quarantine.carriesMarker(path))
    }

    @Test func markedFileIsDetected() throws {
        let path = try tempFile()
        defer { try? FileManager.default.removeItem(atPath: path) }
        let value = "0086;6b1125ec;DevDeck;"
        #expect(setxattr(path, "com.apple.quarantine", value, value.utf8.count, 0, 0) == 0)
        #expect(Quarantine.carriesMarker(path))
        #expect(Quarantine.remove(path))
        #expect(!Quarantine.carriesMarker(path))
    }

    @Test func missingFileCarriesNoMarker() {
        #expect(!Quarantine.carriesMarker("/nicht/vorhanden"))
    }

    @Test func commandWithPathInQuotes() {
        #expect(Quarantine.command(for: "/Users/test/.devdeck/devdeck-mcp") == #"xattr -d com.apple.quarantine "/Users/test/.devdeck/devdeck-mcp""#)
    }
}
