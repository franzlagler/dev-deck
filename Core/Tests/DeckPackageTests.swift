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

    @Test func readsSlidesInManifestOrder() throws {
        let wrapper = package(
            manifest: #"{"language":"de","slides":["b","a"]}"#,
            slides: ["a.html": "<h2>A</h2>", "b.html": "<h2>B</h2>"]
        )
        let deck = try Deck(package: wrapper)
        #expect(deck.language == "de")
        #expect(deck.slides.map(\.id) == ["b", "a"])
        #expect(deck.slides.map(\.html) == ["<h2>B</h2>", "<h2>A</h2>"])
    }

    @Test func missingSlideFileIsError() {
        let wrapper = package(manifest: #"{"language":"de","slides":["missing"]}"#, slides: [:])
        #expect(throws: DeckPackageError.slideMissing("missing")) {
            try Deck(package: wrapper)
        }
    }

    @Test func missingManifestIsError() {
        let wrapper = FileWrapper(directoryWithFileWrappers: [:])
        #expect(throws: DeckPackageError.manifestMissing) {
            try Deck(package: wrapper)
        }
    }

    @Test func writeAndReadYieldsSameDeck() throws {
        let deck = Deck(language: "en", slides: [
            Slide(id: "intro", html: "<h2>Hello</h2>"),
            Slide(id: "end", html: "<h2>Bye</h2>"),
        ])
        #expect(try Deck(package: deck.package()) == deck)
    }

    @Test func newDeckHasASlideWithSlideTitle() {
        let deck = Deck.new(language: "de")
        #expect(deck.slides.count == 1)
        #expect(deck.slides.first?.slideTitle != nil)
    }
}
