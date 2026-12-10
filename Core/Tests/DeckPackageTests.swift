import Foundation
import Testing
@testable import DevDeckCore

@Suite("Deck as a package")
struct DeckPackageTests {
    private func package(manifest: String, slides: [String: String]) -> FileWrapper {
        var children: [String: FileWrapper] = [
            "manifest.json": FileWrapper(regularFileWithContents: Data(manifest.utf8)),
        ]
        let slideFiles = slides.mapValues { FileWrapper(regularFileWithContents: Data($0.utf8)) }
        children["slides"] = FileWrapper(directoryWithFileWrappers: slideFiles)
        return FileWrapper(directoryWithFileWrappers: children)
    }

    @Test func liestSlidesInManifestReihenfolge() throws {
        let wrapper = package(
            manifest: #"{"sprache":"de","slides":["b","a"]}"#,
            slides: ["a.html": "<h2>A</h2>", "b.html": "<h2>B</h2>"]
        )
        let deck = try Deck(package: wrapper)
        #expect(deck.sprache == "de")
        #expect(deck.slides.map(\.id) == ["b", "a"])
        #expect(deck.slides.map(\.html) == ["<h2>B</h2>", "<h2>A</h2>"])
    }

    @Test func fehlendeSlideDateiIstFehler() {
        let wrapper = package(manifest: #"{"sprache":"de","slides":["fehlt"]}"#, slides: [:])
        #expect(throws: DeckPackageFehler.slideFehlt("fehlt")) {
            try Deck(package: wrapper)
        }
    }

    @Test func fehlendesManifestIstFehler() {
        let wrapper = FileWrapper(directoryWithFileWrappers: [:])
        #expect(throws: DeckPackageFehler.manifestFehlt) {
            try Deck(package: wrapper)
        }
    }

    @Test func schreibenUndLesenErgibtDasselbeDeck() throws {
        let deck = Deck(sprache: "en", slides: [
            Slide(id: "intro", html: "<h2>Hello</h2>"),
            Slide(id: "ende", html: "<h2>Bye</h2>"),
        ])
        #expect(try Deck(package: deck.package()) == deck)
    }

    @Test func neuesDeckHatEineSlideMitFolientitel() {
        let deck = Deck.neu(sprache: "de")
        #expect(deck.slides.count == 1)
        #expect(deck.slides.first?.folientitel != nil)
    }
}
