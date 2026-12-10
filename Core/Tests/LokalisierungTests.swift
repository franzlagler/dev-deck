import Foundation
import Testing
@testable import DevDeckCore

@Suite("Lokalisierung der Fachlogik")
struct LocalizationTests {
    @Test func standardIsGerman() {
        #expect(Localization.text("Folie", language: "de") == "Folie")
    }

    @Test func english() {
        #expect(Localization.text("Folie", language: "en") == "Slide")
        #expect(Localization.text("Folie", language: "en-gb") == "Slide")
    }

    @Test func unknownLanguageStaysGerman() {
        #expect(Localization.text("Folie", language: "fr") == "Folie")
    }
}
