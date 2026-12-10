import Foundation
import Testing
@testable import DevDeckCore

/// The cache rechecks only slides that have changed – the result remains that of the Regelwerk.
@Suite("Befunde cache")
struct FindingsStorageTests {
    private func deck(_ htmls: [String]) -> Deck {
        Deck(language: "de", slides: htmls.enumerated().map { Slide(id: "s\($0.offset)", html: $0.element) })
    }

    @Test func resultIsTheOfTheRules() {
        let d = deck(["<h2>A</h2>", "<p>ohne Titel</p>", "<h2>C</h2><img src=\"x.png\">"])
        let storage = FindingsStorage()
        #expect(storage.check(d) == Rules.standard.check(d))
        // Second call with an unchanged deck: the same.
        #expect(storage.check(d) == Rules.standard.check(d))
    }

    @Test func changedSlideIsNewChecked() {
        var d = deck(["<h2>A</h2>", "<h2>B</h2>"])
        let storage = FindingsStorage()
        #expect(storage.check(d).filter { $0.slideID == "s1" }.isEmpty)
        d.slides[1].html = "<p>kein Titel mehr</p>"
        let new = storage.check(d)
        #expect(new == Rules.standard.check(d))
        #expect(!new.filter { $0.slideID == "s1" }.isEmpty)
    }

    @Test func deletedAndMovedSlidesMatch() {
        var d = deck(["<h2>A</h2>", "<p>x</p>", "<h2>C</h2>"])
        let storage = FindingsStorage()
        _ = storage.check(d)
        d.slides.remove(at: 1)
        #expect(storage.check(d) == Rules.standard.check(d))
        d.slides.reverse()
        #expect(storage.check(d) == Rules.standard.check(d))
    }

    @Test func themeSwitchIsRespected() {
        var d = deck(["<h2>A</h2>"])
        let storage = FindingsStorage()
        _ = storage.check(d)
        d.theme = Theme(name: "Different", values: ["color-text": "#777777", "color-background": "#808080"])
        #expect(storage.check(d) == Rules.standard.check(d))
    }
}
