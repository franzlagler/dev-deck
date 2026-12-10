import Foundation
import Testing
@testable import DevDeckCore

/// Stellt sicher, dass das mitgelieferte Beispiel-Deck lesbar ist und die erwarteten Befunde zeigt.
@Suite("Beispiel-Deck")
struct BeispielDeckTests {
    private var demoURL: URL {
        URL(filePath: #filePath)
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Core
            .deletingLastPathComponent() // Projektwurzel
            .appending(path: "Beispiele/Demo.devdeck")
    }

    @Test func demoDeckZeigtBefundeNurAufFehlerhaftenSlides() throws {
        let deck = try Deck(package: FileWrapper(url: demoURL))
        let befunde = Regelwerk.standard.pruefe(deck)
        #expect(deck.slides.map(\.id) == ["titel", "code", "bausteine", "zitat", "ohne-titel", "doppelter-titel", "barrieren"])
        #expect(Set(befunde.compactMap(\.slideID)) == ["ohne-titel", "doppelter-titel", "barrieren"])
        #expect(befunde.allSatisfy { !$0.betrifftDeck })
    }

    @Test func demoDeckHatSeinBildUndKeineVerweisfehler() throws {
        let deck = try Deck(package: FileWrapper(url: demoURL))
        #expect(deck.medien.keys.sorted() == ["architektur.svg"])
        #expect(Verweispruefung.pruefe(deck).isEmpty)
    }

    @Test func barrierenSlideZeigtJedeRegelEinmal() throws {
        let deck = try Deck(package: FileWrapper(url: demoURL))
        let regeln = Regelwerk.standard.pruefe(deck).filter { $0.slideID == "barrieren" }.map(\.regel)
        #expect(regeln == [.ueberschriften, .textalternative, .links, .tabellen, .tabellenNamen])
    }
}
