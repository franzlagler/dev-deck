import Foundation
import Testing
@testable import DevDeckCore

@Suite("Localization of the domain logic")
struct LocalizationTests {
    @Test func germanIsTheTranslation() {
        #expect(Localization.text("Slide", language: "de") == "Folie")
        #expect(Localization.text("Slide", language: "de-at") == "Folie")
    }

    @Test func englishIsTheSourceLanguage() {
        #expect(Localization.text("Slide", language: "en") == "Slide")
        #expect(Localization.text("Slide", language: "en-gb") == "Slide")
    }

    @Test func unknownLanguageStaysEnglish() {
        #expect(Localization.text("Slide", language: "fr") == "Slide")
    }
}
