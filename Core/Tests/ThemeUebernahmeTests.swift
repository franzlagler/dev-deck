import Testing
@testable import DevDeckCore

/// Feinabstimmung der mitgelieferten Themes aus dem Entwicklermodus (ADR 0060), dauerhaft im Quelltext.
@Suite("Übernommene Feinabstimmung")
struct ThemeUebernahmeTests {
    @Test func hellUndDunkelAgendaZahlenMd() {
        #expect(ThemeBibliothek.hell.wert("shadow-offset") == "0px")
        #expect(ThemeBibliothek.hell.gestaltung("agenda-number-size") == "md")
        #expect(ThemeBibliothek.dunkel.gestaltung("agenda-number-size") == "md")
        #expect(ThemeBibliothek.dunkel.gestaltung("chart-grid") == "dots")
    }

    @Test func useCaseNachgeschaerft() {
        let u = ThemeBibliothek.usecase
        #expect(u.wert("color-chart-border") == "#4a4a55")
        #expect(u.wert("letter-spacing-heading") == "-0.04em")
        #expect(u.wert("table-lines-weight") == TabellenLinienstaerke.alle.wert)
        #expect(u.gestaltung("agenda-number-size") == "lg")
    }

    @Test func studioMitEigenemAgendaFormat() {
        #expect(ThemeBibliothek.studio.gestaltung("agenda-numbers") == "custom")
    }

    @Test func weichOhneCodeRahmen() {
        #expect(ThemeBibliothek.weich.wert("code-border-width") == "0px")
    }
}
