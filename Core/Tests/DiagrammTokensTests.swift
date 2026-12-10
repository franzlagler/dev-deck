import Foundation
import Testing
@testable import DevDeckCore

/// Dedicated Tokens for charts and a dedicated group in the Theme editor (ADR 0045).
@Suite("Chart Tokens")
struct DiagrammTokensTests {
    private let namen = ["color-chart-grid", "color-chart-border", "color-chart-1", "color-chart-2", "color-chart-3",
                         "color-chart-4", "color-chart-5", "color-chart-6"]

    @Test func eigeneGruppeMitAchtTokens() {
        // After that follow the two table Tokens (own section in the Theme editor).
        #expect(TokenGruppe.diagramme.tokens.map(\.name) == namen + ["table-lines-weight"])
        for name in namen { #expect(TokenSchema.token(name)?.gruppe == .diagramme, "\(name)") }
        // The group sits between boxes and code.
        let reihenfolge = TokenGruppe.allCases
        #expect(reihenfolge.firstIndex(of: .diagramme) == reihenfolge.firstIndex(of: .kaesten)! + 1)
    }

    @Test func standardwerteFolgenDemBisherigenAussehen() {
        // Without their own value, existing Themes look the same as before.
        let erbt = ["color-chart-grid": "color-box-border", "color-chart-border": "color-box-border", "color-chart-1": "color-accent",
                    "color-chart-2": "color-text", "color-chart-3": "color-info", "color-chart-4": "color-success",
                    "color-chart-5": "color-warning", "color-chart-6": "color-error"]
        for (name, von) in erbt { #expect(TokenSchema.token(name)?.erbtVon == von, "\(name)") }
        let theme = Theme(name: "T", werte: ["color-box-border": "#123456", "color-accent": "#abcdef"])
        #expect(theme.wert("color-chart-grid") == "#123456")
        #expect(theme.wert("color-chart-1") == "#abcdef")
        #expect(Theme(name: "T", werte: ["color-chart-1": "#000000"]).wert("color-chart-1") == "#000000")
    }

    @Test func titelSindEindeutigUndUebersetzt() {
        let kurz = TokenGruppe.diagramme.tokens.map(\.editorTitel).dropLast(1).map { $0 }
        #expect(Set(kurz).count == kurz.count)
        #expect(kurz == ["Hilfslinien", "Rahmen und Achse", "Reihe 1", "Reihe 2", "Reihe 3", "Reihe 4", "Reihe 5", "Reihe 6"])
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(TokenGruppe.diagramme.name == "Charts and tables")
            #expect(TokenGruppe.diagramme.tokens.map(\.editorTitel).dropLast(1) == ["Grid lines", "Border and axis", "Series 1", "Series 2", "Series 3", "Series 4", "Series 5", "Series 6"])
        }
    }

    @Test func diagrammeNutzenDieTokens() {
        let html = Diagramme.bereite("""
        <table class="chart-bar"><caption>A</caption>
        <tr><td></td><th scope="col">x</th><th scope="col">y</th></tr>
        <tr><th scope="row">a</th><td>1</td><td>2</td></tr></table>
        """)
        #expect(html.contains("var(--color-chart-1)") && html.contains("var(--color-chart-2)"))
        #expect(!html.contains("var(--color-accent)") && !html.contains("var(--color-info)"))
        let stil = FolienGeruest.folienStil
        #expect(stil.contains(".chart .gitter { stroke: var(--color-chart-grid);"))
        #expect(stil.contains(".chart .nulllinie { stroke: var(--color-chart-border);"))
        #expect(stil.contains(".chart :is(.bar, .segment, .legende) { stroke: var(--color-chart-border);"))
    }

    @Test func kontrastDerReihenUndDesRahmens() {
        // Without custom series colors there are no additional pairs: accent, text, info … are already covered.
        #expect(!Theme(name: "T").kontrastpaare.contains { $0.vordergrund.hasPrefix("color-chart") || $0.hintergrund.hasPrefix("color-chart") })
        // Custom series color: 3 : 1 against the background, and the text on it 4.5 : 1.
        let eigen = Theme(name: "T", werte: ["color-chart-2": "#336699"]).kontrastpaare
        #expect(eigen.contains { $0.vordergrund == "color-chart-2" && $0.hintergrund == "color-background" && $0.minimum == 3 })
        #expect(eigen.contains { $0.vordergrund == "color-background" && $0.hintergrund == "color-chart-2" && $0.minimum == 4.5 })
        // A series color that is too light is reported.
        let theme = Theme(name: "T", werte: ["color-chart-3": "#f0f0f0"])
        #expect(theme.kontrastpaare.contains { $0.vordergrund == "color-chart-3" })
        let befunde = Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [], theme: theme)).filter { $0.regel == .kontrast }
        #expect(!befunde.isEmpty)
    }

    @Test func musterfolienZeigenBalkenUndDonut() {
        let folien = TokenGruppe.diagramme.musterfolien
        #expect(folien.map(\.id) == ["diagramme-balken", "diagramme-donut", "diagramme-tabelle"])
        #expect(folien[2].html.contains("<table>") && folien[2].html.contains(#"<th scope="col">"#))
        #expect(folien[0].html.contains(#"class="chart-bar""#))
        #expect(folien[1].html.contains(#"class="chart-donut push-center""#))
        // The donut sits centered including its label; the label then sits above the ring.
        #expect(folien[1].html.contains(#"<caption class="push-center">"#))
        // The donut shows all six series colors.
        #expect(Diagramme.bereite(folien[1].html).components(separatedBy: #"class="segment""#).count == 7)
    }
}
