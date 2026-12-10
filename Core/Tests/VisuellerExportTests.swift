import Foundation
import Testing
@testable import DevDeckCore

@Suite("Visueller Export")
struct VisualExportTests {
    /// Slide 1 without steps, slide 2 with two code steps, slide 3 without.
    private let deck = Deck(language: "de", slides: [
        Slide(id: "a", html: "<h2>Start</h2>"),
        Slide(id: "b", html: "<h2>Code</h2><pre><code data-steps=\"1 | 2\">x\ny</code></pre>"),
        Slide(id: "c", html: "<h2>Ende</h2>"),
    ])

    @Test func standardOptions() {
        let options = VisualExport.Options()
        #expect(options.pagePerStep == false)
        #expect(options.withNotes == false)
        #expect(options.withTextVersion == true)
    }

    @Test func aPagePerSlide() {
        let pages = VisualExport.pages(for: deck, perStep: false)
        #expect(pages == [.init(slide: 0, step: nil), .init(slide: 1, step: nil), .init(slide: 2, step: nil)])
    }

    @Test func aPagePerStepLikeInTalk() {
        let pages = VisualExport.pages(for: deck, perStep: true)
        #expect(pages == [
            .init(slide: 0, step: nil),
            .init(slide: 1, step: nil), .init(slide: 1, step: 1), .init(slide: 1, step: 2),
            .init(slide: 2, step: nil),
        ])
    }

    @Test func fileNamesFromTheTitle() {
        let names = VisualExport.FileNames(title: "Dev Deck")
        #expect(names.folder == "Dev Deck – PDF")
        #expect(names.pdf == "Dev Deck.pdf")
        #expect(names.textVersion == "Dev Deck – Textfassung.html")
    }

    @Test func fileNamesWithoutForbiddenCharacter() {
        let names = VisualExport.FileNames(title: "Swift: 1/2 ")
        #expect(names.pdf == "Swift – 1-2.pdf")
    }

    @Test func titleOfTheDecks() {
        #expect(VisualExport.title(of: deck) == "Start")
        #expect(VisualExport.title(of: Deck(language: "de", slides: [])) == "Präsentation")
    }

    @Test func notesPagesAreA4Portrait() {
        #expect(VisualExport.notesPage == CGSize(width: 595, height: 842))
    }
}
