import Testing
@testable import DevDeckCore

/// Table lines (ADR 0062): header row and row header thick, everything else thin; selectable are vertical lines and „alle dick“.
@Suite("Linien der Tabellen")
struct TabellenStilTests {
    private func css(_ werte: [String: String] = [:]) -> String {
        FolienGeruest.folienStil + "\n" + Gestaltung.css(fuer: Theme(name: "T", werte: werte))
    }

    private let dick = "max(var(--border-width), var(--line-width))"

    @Test func einTokenImReiterDiagrammeUndTabellen() {
        #expect(TokenSchema.token("table-lines-weight")?.gruppe == .diagramme)
        // Vertical lines between the columns no longer exist (ADR 0077).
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
        // Rows: 1 px; header row and row header: at least the line weight, in heading color.
        #expect(stil.contains("table:not(.matrix) :is(th, td) { border-bottom: 1px solid var(--color-chart-grid); }"))
        #expect(stil.contains(#"table:not(.matrix) th[scope="col"] { border-bottom: \#(dick) solid var(--color-heading); }"#))
        #expect(stil.contains(#"table:not(.matrix) th[scope="row"] { border-right: \#(dick) solid var(--color-heading); }"#))
        // Only the last row of the table, never the row in <thead>: it is also „letztes Kind“ there and would otherwise lose its thick line.
        #expect(stil.contains("table:not(.matrix) > :is(tbody, tfoot):last-of-type > tr:last-child > :is(th, td) { border-bottom: 0; }"))
        #expect(!stil.contains("table:not(.matrix) tr:last-child > :is(th, td)"))
        #expect(!stil.contains("th { background: var(--color-accent)"))
        #expect(!stil.contains("border-right: 1px solid var(--color-chart-grid)"))
    }

    @Test func dieLeereEckeIstEineKopfzelle() {
        // Empty cell at the top left with header row and row header: it carries the lines of both headers.
        #expect(css().contains(#"table:not(.matrix) tr:has(> th[scope="col"]) > td:empty:first-child { border-bottom: \#(dick) solid var(--color-heading); border-right: \#(dick) solid var(--color-heading); }"#))
    }

    @Test func dieLinieDesZeilenkopfsLaeuftDurchDieKopfzeile() {
        // The first header cell carries the same line as the row headers, otherwise it would be missing exactly in the header row.
        #expect(css().contains(#"table:not(.matrix):has(th[scope="row"]) tr:has(> th[scope="col"]) > th[scope="col"]:first-child { border-right: \#(dick) solid var(--color-heading); }"#))
    }

    @Test func keineSenkrechtenLinienZwischenDenSpalten() {
        // An old deck with the former value does not get it either.
        let stil = css(["table-lines-vertical": "on"])
        #expect(!stil.contains(":not(:last-child) { border-right"))
        #expect(!stil.contains("not(th[scope=\"col\"]):not(:last-child)"))
    }

    @Test func alleLinienDick() {
        let stil = css(["table-lines-weight": "all"])
        #expect(stil.contains("table:not(.matrix) :is(th, td) { border-bottom: \(dick) solid var(--color-chart-grid); }"))
    }

    @Test func matrixKopfzellenSindNurBeschriftung() {
        // The headers of the matrix are labels without surface and line; the cells remain boxes (ADR 0062).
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
            // Use Case and Signal set all lines thick.
            let dick = ["usecase", "signal"].contains(theme.kennung)
            #expect(theme.wert("table-lines-weight") == (dick ? "all" : "header"), "\(theme.kennung)")
        }
    }
}

@Suite("Hervorheben mit mark")
struct MarkAbstandTests {
    @Test func textKlebtNichtImMarker() {
        // Padding all around, not only at the sides: otherwise the surface sits flush against the text. It does not change the line height.
        #expect(FolienGeruest.folienStil.contains("mark { background: var(--color-accent); color: var(--color-on-accent); padding: 0.1em 0.35em;"))
    }
}
