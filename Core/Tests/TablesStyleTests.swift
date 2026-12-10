import Testing
@testable import DevDeckCore

/// Table lines (ADR 0062): header row and row header thick, everything else thin; selectable are vertical lines and „alle dick“.
@Suite("Linien der Tabellen")
struct TablesStyleTests {
    private func css(_ values: [String: String] = [:]) -> String {
        SlidesScaffold.slidesStyle + "\n" + Design.css(for: Theme(name: "T", values: values))
    }

    private let thick = "max(var(--border-width), var(--line-width))"

    @Test func aTokenInTabChartsAndTables() {
        #expect(TokenSchema.token("table-lines-weight")?.group == .charts)
        // Vertical lines between the columns no longer exist (ADR 0077).
        #expect(TokenSchema.token("table-lines-vertical") == nil)
        #expect(TokenSchema.token("table-lines-weight")?.defaultValue == "header")
        #expect(TablesLineWidth.allCases.map(\.value) == ["header", "all"])
    }

    @Test func onlyAllowedValuesFit() {
        #expect(TokenSchema.token("table-lines-weight")?.check("all") == nil)
        #expect(TokenSchema.token("table-lines-weight")?.check("") != nil)
    }

    @Test func standardHeaderThickRestThin() {
        let style = css()
        // Rows: 1 px; header row and row header: at least the line weight, in heading color.
        #expect(style.contains("table:not(.matrix) :is(th, td) { border-bottom: 1px solid var(--color-chart-grid); }"))
        #expect(style.contains(#"table:not(.matrix) th[scope="col"] { border-bottom: \#(thick) solid var(--color-heading); }"#))
        #expect(style.contains(#"table:not(.matrix) th[scope="row"] { border-right: \#(thick) solid var(--color-heading); }"#))
        // Only the last row of the table, never the row in <thead>: it is also „letztes Kind“ there and would otherwise lose its thick line.
        #expect(style.contains("table:not(.matrix) > :is(tbody, tfoot):last-of-type > tr:last-child > :is(th, td) { border-bottom: 0; }"))
        #expect(!style.contains("table:not(.matrix) tr:last-child > :is(th, td)"))
        #expect(!style.contains("th { background: var(--color-accent)"))
        #expect(!style.contains("border-right: 1px solid var(--color-chart-grid)"))
    }

    @Test func theEmptyCornerIsAHeaderCell() {
        // Empty cell at the top left with header row and row header: it carries the lines of both headers.
        #expect(css().contains(#"table:not(.matrix) tr:has(> th[scope="col"]) > td:empty:first-child { border-bottom: \#(thick) solid var(--color-heading); border-right: \#(thick) solid var(--color-heading); }"#))
    }

    @Test func theLineOfTheRowHeaderRunsThroughTheHeaderRow() {
        // The first header cell carries the same line as the row headers, otherwise it would be missing exactly in the header row.
        #expect(css().contains(#"table:not(.matrix):has(th[scope="row"]) tr:has(> th[scope="col"]) > th[scope="col"]:first-child { border-right: \#(thick) solid var(--color-heading); }"#))
    }

    @Test func noVerticalLinesBetweenTheColumns() {
        // An old deck with the former value does not get it either.
        let style = css(["table-lines-vertical": "on"])
        #expect(!style.contains(":not(:last-child) { border-right"))
        #expect(!style.contains("not(th[scope=\"col\"]):not(:last-child)"))
    }

    @Test func allLinesThick() {
        let style = css(["table-lines-weight": "all"])
        #expect(style.contains("table:not(.matrix) :is(th, td) { border-bottom: \(thick) solid var(--color-chart-grid); }"))
    }

    @Test func matrixHeaderCellsAreOnlyLabel() {
        // The headers of the matrix are labels without surface and line; the cells remain boxes (ADR 0062).
        let style = css()
        #expect(style.contains(".matrix th { background: none; color: var(--color-heading); border: 0; border-radius: 0; }"))
        #expect(!style.contains(".matrix th { background: none; color: var(--color-heading); border: 0; border-bottom"))
    }

    @Test func tablesWithoutFrameAndFill() {
        let style = css()
        #expect(style.contains("table:not(.matrix) { border: 0; }"))
        #expect(!style.contains("table:not(.matrix) tr:nth-child(even)"))
    }

    @Test func allBundledThemesHaveLines() {
        for theme in [ThemeLibrary.light] + ThemeLibrary.bundled {
            // Use Case and Signal set all lines thick.
            let thick = ["usecase", "signal"].contains(theme.identifier)
            #expect(theme.value("table-lines-weight") == (thick ? "all" : "header"), "\(theme.identifier)")
        }
    }
}

@Suite("Hervorheben mit mark")
struct MarkGapTests {
    @Test func textSticksNotInMarker() {
        // Padding all around, not only at the sides: otherwise the surface sits flush against the text. It does not change the line height.
        #expect(SlidesScaffold.slidesStyle.contains("mark { background: var(--color-accent); color: var(--color-on-accent); padding: 0.1em 0.35em;"))
    }
}
