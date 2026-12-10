import Testing
@testable import DevDeckCore

/// Fine-tuning of the built-in Themes from developer mode (ADR 0060), permanently in the source code.
@Suite("Übernommene Feinabstimmung")
struct ThemeAdoptionTests {
    @Test func lightAndDarkAgendaNumbersMd() {
        #expect(ThemeLibrary.light.value("shadow-offset") == "0px")
        #expect(ThemeLibrary.light.design("agenda-number-size") == "md")
        #expect(ThemeLibrary.dark.design("agenda-number-size") == "md")
        #expect(ThemeLibrary.dark.design("chart-grid") == "dots")
    }

    @Test func useCaseRefined() {
        let u = ThemeLibrary.usecase
        #expect(u.value("color-chart-border") == "#4a4a55")
        #expect(u.value("letter-spacing-heading") == "-0.04em")
        #expect(u.value("table-lines-weight") == TablesLineWidth.all.value)
        #expect(u.design("agenda-number-size") == "lg")
    }

    @Test func studioWithOwnAgendaFormat() {
        #expect(ThemeLibrary.studio.design("agenda-numbers") == "custom")
    }

    @Test func softWithoutCodeFrame() {
        #expect(ThemeLibrary.soft.value("code-border-width") == "0px")
    }
}
