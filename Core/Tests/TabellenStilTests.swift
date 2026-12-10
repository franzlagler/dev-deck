import Testing
@testable import DevDeckCore

/// Linien der Tabellen (ADR 0062): Kopfzeile und Zeilenkopf dick, alles andere dünn; wählbar sind senkrechte Linien und „alle dick“.
@Suite("Linien der Tabellen")
struct TabellenStilTests {
    private func css(_ werte: [String: String] = [:]) -> String {
        FolienGeruest.folienStil + "\n" + Gestaltung.css(fuer: Theme(name: "T", werte: werte))
    }

    private let dick = "max(var(--border-width), var(--line-width))"

    @Test func einTokenImReiterDiagrammeUndTabellen() {
        #expect(TokenSchema.token("table-lines-weight")?.gruppe == .diagramme)
        // Senkrechte Linien zwischen den Spalten gibt es nicht mehr (ADR 0077).
        #expect(TokenSchema.token("table-lines-vertical") == nil)
        #expect(TokenSchema.token("table-lines-weight")?.standardwert == "header")
        #expect(TabellenLinienstaerke.allCases.map(\.wert) == ["header", "all"])
    }

    @Test func nurErlaubteWertePassen() {
        #expect(TokenSchema.token("table-lines-weight")?.pruefe("all") == nil)
        #expect(TokenSchema.token("table-lines-weight")?.pruefe("") != nil)
    }

    @Test func standardKopfDickRestDuenn() {
        let stil = css()
        // Zeilen: 1 px; Kopfzeile und Zeilenkopf: mindestens die Linienstärke, in Überschriftenfarbe.
        #expect(stil.contains("table:not(.matrix) :is(th, td) { border-bottom: 1px solid var(--color-chart-grid); }"))
        #expect(stil.contains(#"table:not(.matrix) th[scope="col"] { border-bottom: \#(dick) solid var(--color-heading); }"#))
        #expect(stil.contains(#"table:not(.matrix) th[scope="row"] { border-right: \#(dick) solid var(--color-heading); }"#))
        // Nur die letzte Zeile der Tabelle, nie die Zeile im <thead>: Sie ist dort auch „letztes Kind“ und verlöre sonst ihre dicke Linie.
        #expect(stil.contains("table:not(.matrix) > :is(tbody, tfoot):last-of-type > tr:last-child > :is(th, td) { border-bottom: 0; }"))
        #expect(!stil.contains("table:not(.matrix) tr:last-child > :is(th, td)"))
        #expect(!stil.contains("th { background: var(--color-accent)"))
        #expect(!stil.contains("border-right: 1px solid var(--color-chart-grid)"))
    }

    @Test func dieLeereEckeIstEineKopfzelle() {
        // Leere Zelle oben links bei Kopfzeile und Zeilenkopf: Sie trägt die Linien beider Köpfe.
        #expect(css().contains(#"table:not(.matrix) tr:has(> th[scope="col"]) > td:empty:first-child { border-bottom: \#(dick) solid var(--color-heading); border-right: \#(dick) solid var(--color-heading); }"#))
    }

    @Test func dieLinieDesZeilenkopfsLaeuftDurchDieKopfzeile() {
        // Die erste Kopfzelle trägt dieselbe Linie wie die Zeilenköpfe, sonst fehlt sie genau in der Kopfzeile.
        #expect(css().contains(#"table:not(.matrix):has(th[scope="row"]) tr:has(> th[scope="col"]) > th[scope="col"]:first-child { border-right: \#(dick) solid var(--color-heading); }"#))
    }

    @Test func keineSenkrechtenLinienZwischenDenSpalten() {
        // Auch ein altes Deck mit dem früheren Wert bekommt sie nicht.
        let stil = css(["table-lines-vertical": "on"])
        #expect(!stil.contains(":not(:last-child) { border-right"))
        #expect(!stil.contains("not(th[scope=\"col\"]):not(:last-child)"))
    }

    @Test func alleLinienDick() {
        let stil = css(["table-lines-weight": "all"])
        #expect(stil.contains("table:not(.matrix) :is(th, td) { border-bottom: \(dick) solid var(--color-chart-grid); }"))
    }

    @Test func matrixKopfzellenSindNurBeschriftung() {
        // Die Köpfe der Matrix sind Beschriftung ohne Fläche und Linie; die Zellen bleiben Kästen (ADR 0062).
        let stil = css()
        #expect(stil.contains(".matrix th { background: none; color: var(--color-heading); border: 0; border-radius: 0; }"))
        #expect(!stil.contains(".matrix th { background: none; color: var(--color-heading); border: 0; border-bottom"))
    }

    @Test func tabellenOhneRahmenUndFuellung() {
        let stil = css()
        #expect(stil.contains("table:not(.matrix) { border: 0; }"))
        #expect(!stil.contains("table:not(.matrix) tr:nth-child(even)"))
    }

    @Test func alleMitgeliefertenThemesHabenLinien() {
        for theme in [ThemeBibliothek.hell] + ThemeBibliothek.mitgeliefert {
            // Use Case und Signal setzen alle Linien dick.
            let dick = ["usecase", "signal"].contains(theme.kennung)
            #expect(theme.wert("table-lines-weight") == (dick ? "all" : "header"), "\(theme.kennung)")
        }
    }
}

@Suite("Hervorheben mit mark")
struct MarkAbstandTests {
    @Test func textKlebtNichtImMarker() {
        // Innenabstand rundum, nicht nur seitlich: Die Fläche liegt sonst bündig am Text. Er ändert die Zeilenhöhe nicht.
        #expect(FolienGeruest.folienStil.contains("mark { background: var(--color-accent); color: var(--color-on-accent); padding: 0.1em 0.35em;"))
    }
}
