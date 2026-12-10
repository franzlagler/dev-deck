import Foundation
import Testing
@testable import DevDeckCore

/// The cache rechecks only slides that have changed – the result remains that of the Regelwerk.
@Suite("Befunde cache")
struct BefundeSpeicherTests {
    private func deck(_ htmls: [String]) -> Deck {
        Deck(sprache: "de", slides: htmls.enumerated().map { Slide(id: "s\($0.offset)", html: $0.element) })
    }

    @Test func ergebnisIstDasDesRegelwerks() {
        let d = deck(["<h2>A</h2>", "<p>ohne Titel</p>", "<h2>C</h2><img src=\"x.png\">"])
        let speicher = BefundeSpeicher()
        #expect(speicher.pruefe(d) == Regelwerk.standard.pruefe(d))
        // Second call with an unchanged deck: the same.
        #expect(speicher.pruefe(d) == Regelwerk.standard.pruefe(d))
    }

    @Test func geaenderteFolieWirdNeuGeprueft() {
        var d = deck(["<h2>A</h2>", "<h2>B</h2>"])
        let speicher = BefundeSpeicher()
        #expect(speicher.pruefe(d).filter { $0.slideID == "s1" }.isEmpty)
        d.slides[1].html = "<p>kein Titel mehr</p>"
        let neu = speicher.pruefe(d)
        #expect(neu == Regelwerk.standard.pruefe(d))
        #expect(!neu.filter { $0.slideID == "s1" }.isEmpty)
    }

    @Test func geloeschteUndVerschobeneFoliennStimmen() {
        var d = deck(["<h2>A</h2>", "<p>x</p>", "<h2>C</h2>"])
        let speicher = BefundeSpeicher()
        _ = speicher.pruefe(d)
        d.slides.remove(at: 1)
        #expect(speicher.pruefe(d) == Regelwerk.standard.pruefe(d))
        d.slides.reverse()
        #expect(speicher.pruefe(d) == Regelwerk.standard.pruefe(d))
    }

    @Test func themeWechselWirdBeruecksichtigt() {
        var d = deck(["<h2>A</h2>"])
        let speicher = BefundeSpeicher()
        _ = speicher.pruefe(d)
        d.theme = Theme(name: "Anders", werte: ["color-text": "#777777", "color-background": "#808080"])
        #expect(speicher.pruefe(d) == Regelwerk.standard.pruefe(d))
    }
}
