import Foundation
import Testing
@testable import DevDeckCore

/// Prüft jedes fest mitgelieferte Theme – sobald welche eingetragen sind.
@Suite("Mitgelieferte Themes")
struct MitgelieferteThemesTests {
    @Test(arguments: ThemeBibliothek.fest)
    func ohneKontrastBefunde(_ theme: Theme) {
        var slides = GestaltungsSchema.bereiche.map { GestaltungsSchema.musterfolie(fuer: $0) }
        slides += ["Titelfolie", "Section"].map { GestaltungsSchema.musterfolie(fuer: $0, mitHintergrundbild: true) }
        // Der Hinweis „Prüfe selbst“ auf einem unveränderten Bild (ADR 0029) gehört zum Bild des Themes: Dass der Text darauf
        // lesbar ist, prüft „Titelhintergründe der Themes“ gegen das Bild selbst.
        let befunde = Regelwerk.standard.pruefe(Deck(sprache: "de", slides: slides, theme: theme)).filter { $0.regel != .textAufBild }
        #expect(befunde.isEmpty, "\(theme.name): \(befunde.map(\.meldung))")
    }

    /// Section hat keinen eigenen Hintergrund: Sie steht auf demselben wie die Titelfolie.
    @Test(arguments: ThemeBibliothek.fest)
    func sectionHatDenHintergrundDerTitelfolie(_ theme: Theme) {
        #expect(theme.eigenerHintergrund("section-background") == theme.eigenerHintergrund("title-background"), "\(theme.name)")
        #expect(theme.gestaltung("section-background") == theme.gestaltung("title-background"), "\(theme.name)")
    }

    @Test(arguments: ThemeBibliothek.fest)
    func nurGueltigeWerte(_ theme: Theme) {
        for (token, wert) in theme.werte {
            #expect(TokenSchema.token(token)?.pruefe(wert) == nil, "\(theme.name): \(token) = \(wert)")
        }
    }

    @Test(arguments: ThemeBibliothek.fest)
    func schriftenFallenAufSystemschriftenZurueck(_ theme: Theme) {
        for token in ["font-heading", "font-body", "font-code"] {
            let letzte = theme.wert(token).split(separator: ",").last?.trimmingCharacters(in: .whitespaces) ?? ""
            #expect(["sans-serif", "serif", "monospace", "-apple-system"].contains(letzte) || letzte.hasSuffix("system-ui"), "\(theme.name): \(token)")
        }
    }

    /// Die sechs Reihenfarben der Diagramme: Jede ist vom Hintergrund klar zu trennen (3 : 1) und keine gleicht einer anderen.
    @Test(arguments: ThemeBibliothek.fest)
    func diagrammfarbenSindEinzigartigUndKontrastreich(_ theme: Theme) throws {
        let hintergrund = try #require(Farbe(css: theme.wert("color-background")))
        let reihen = try (1...6).map { try #require(Farbe(css: theme.wert("color-chart-\($0)")), "\(theme.name): Reihe \($0)") }
        for (nummer, farbe) in reihen.enumerated() {
            #expect(farbe.kontrast(zu: hintergrund) >= 3, "\(theme.name): Reihe \(nummer + 1)")
        }
        #expect(Set(reihen.map(\.hex)).count == 6, "\(theme.name): doppelte Reihenfarbe")
        // Reihe 2 bis 6 sind weder die Textfarbe noch eine Statusfarbe (Erfolg, Warnung, Fehler).
        let status = ["color-text", "color-success", "color-warning", "color-error"].compactMap { Farbe(css: theme.wert($0))?.hex }
        // Reihe 1 ist der Akzent und darf einer Statusfarbe gleichen (Terminal: Grün).
        for (nummer, farbe) in reihen.enumerated().dropFirst() {
            #expect(!status.contains(farbe.hex), "\(theme.name): Reihe \(nummer + 1) gleicht Text- oder Statusfarbe")
        }
    }

    @Test func kennungenSindEindeutig() {
        let kennungen = ThemeBibliothek.mitgeliefert.map(\.kennung) + [ThemeBibliothek.standardKennung]
        #expect(Set(kennungen).count == kennungen.count)
    }

    @Test func festSindStandardUndMitgelieferte() throws {
        var bibliothek = ThemeBibliothek()
        #expect(ThemeBibliothek.istFest(ThemeBibliothek.standardKennung))
        #expect(bibliothek.alle.map(\.kennung) == [ThemeBibliothek.standardKennung] + ThemeBibliothek.mitgeliefert.map(\.kennung))
        let eigenes = bibliothek.neu(name: "Eigenes")
        #expect(!ThemeBibliothek.istFest(eigenes.kennung))
        // Ein Duplikat übernimmt auch die Hintergründe der Vorlagen.
        var quelle = eigenes
        quelle.hintergruende = ["title-background": .farbe("#0b2e59")]
        quelle.gestaltungswerte["title-background"] = "color"
        try bibliothek.speichere(quelle)
        #expect(try bibliothek.dupliziere(quelle.kennung, name: "Kopie").hintergruende == quelle.hintergruende)
    }
}
