import Foundation
import Testing
@testable import DevDeckCore

/// Checks every built-in Theme – as soon as any are registered.
@Suite("Mitgelieferte Themes")
struct MitgelieferteThemesTests {
    @Test(arguments: ThemeBibliothek.fest)
    func ohneKontrastBefunde(_ theme: Theme) {
        var slides = GestaltungsSchema.bereiche.map { GestaltungsSchema.musterfolie(fuer: $0) }
        slides += ["Titelfolie", "Section"].map { GestaltungsSchema.musterfolie(fuer: $0, mitHintergrundbild: true) }
        // The note „Prüfe selbst“ on an unchanged image (ADR 0029) belongs to the Theme's image: whether the text on it is
        // legible is checked by „Titelhintergründe der Themes“ against the image itself.
        let befunde = Regelwerk.standard.pruefe(Deck(sprache: "de", slides: slides, theme: theme)).filter { $0.regel != .textAufBild }
        #expect(befunde.isEmpty, "\(theme.name): \(befunde.map(\.meldung))")
    }

    /// Section has no background of its own: it sits on the same one as the Titelfolie.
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

    /// The six series colors of the charts: each is clearly distinguishable from the background (3 : 1) and none equals another.
    @Test(arguments: ThemeBibliothek.fest)
    func diagrammfarbenSindEinzigartigUndKontrastreich(_ theme: Theme) throws {
        let hintergrund = try #require(Farbe(css: theme.wert("color-background")))
        let reihen = try (1...6).map { try #require(Farbe(css: theme.wert("color-chart-\($0)")), "\(theme.name): Reihe \($0)") }
        for (nummer, farbe) in reihen.enumerated() {
            #expect(farbe.kontrast(zu: hintergrund) >= 3, "\(theme.name): Reihe \(nummer + 1)")
        }
        #expect(Set(reihen.map(\.hex)).count == 6, "\(theme.name): doppelte Reihenfarbe")
        // Series 2 to 6 are neither the text color nor a status color (success, warning, error).
        let status = ["color-text", "color-success", "color-warning", "color-error"].compactMap { Farbe(css: theme.wert($0))?.hex }
        // Series 1 is the accent and may equal a status color (Terminal: green).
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
        // A duplicate also takes over the backgrounds of the Vorlagen.
        var quelle = eigenes
        quelle.hintergruende = ["title-background": .farbe("#0b2e59")]
        quelle.gestaltungswerte["title-background"] = "color"
        try bibliothek.speichere(quelle)
        #expect(try bibliothek.dupliziere(quelle.kennung, name: "Kopie").hintergruende == quelle.hintergruende)
    }
}
