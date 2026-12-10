import Foundation
import Testing
@testable import DevDeckCore

@Suite("Lokalisierung der Fachlogik")
struct LokalisierungTests {
    @Test func standardIstDeutsch() {
        #expect(Lokalisierung.text("Folie", sprache: "de") == "Folie")
    }

    @Test func englisch() {
        #expect(Lokalisierung.text("Folie", sprache: "en") == "Slide")
        #expect(Lokalisierung.text("Folie", sprache: "en-GB") == "Slide")
    }

    @Test func unbekannteSpracheBleibtDeutsch() {
        #expect(Lokalisierung.text("Folie", sprache: "fr") == "Folie")
    }
}
