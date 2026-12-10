import Foundation
import Testing
@testable import DevDeckCore

/// Eine aus der Sandbox kopierte Datei trägt die Quarantäne-Markierung; macOS startet sie dann nicht (ADR 0058).
@Suite("Quarantäne des Hilfsprogramms")
struct QuarantaeneTests {
    private func tempDatei() throws -> String {
        let pfad = NSTemporaryDirectory() + "q-\(UUID().uuidString)"
        try Data("x".utf8).write(to: URL(fileURLWithPath: pfad))
        return pfad
    }

    @Test func dateiOhneMarkierungIstFrei() throws {
        let pfad = try tempDatei()
        defer { try? FileManager.default.removeItem(atPath: pfad) }
        #expect(!Quarantaene.traegtMarkierung(pfad))
    }

    @Test func markierteDateiWirdErkannt() throws {
        let pfad = try tempDatei()
        defer { try? FileManager.default.removeItem(atPath: pfad) }
        let wert = "0086;6b1125ec;DevDeck;"
        #expect(setxattr(pfad, "com.apple.quarantine", wert, wert.utf8.count, 0, 0) == 0)
        #expect(Quarantaene.traegtMarkierung(pfad))
        #expect(Quarantaene.entferne(pfad))
        #expect(!Quarantaene.traegtMarkierung(pfad))
    }

    @Test func fehlendeDateiTraegtKeineMarkierung() {
        #expect(!Quarantaene.traegtMarkierung("/nicht/vorhanden"))
    }

    @Test func befehlMitPfadInAnfuehrungszeichen() {
        #expect(Quarantaene.befehl(fuer: "/Users/test/.devdeck/devdeck-mcp") == #"xattr -d com.apple.quarantine "/Users/test/.devdeck/devdeck-mcp""#)
    }
}
