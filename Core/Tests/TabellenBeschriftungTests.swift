import Foundation
import Testing
@testable import DevDeckCore

/// Caption (`<caption>`) of tables, also of Matrix and Vergleich: left by default, movable via class,
/// at the end of the table below it (ADR 0048).
@Suite("Beschriftung von Tabellen")
struct TabellenBeschriftungTests {
    private let stil = FolienGeruest.folienStil

    @Test func linksIstDerStandard() {
        #expect(stil.contains("caption { text-align: left; padding: 0 calc(var(--size-md) * 0.6) 0.4em;"))
    }

    /// One caption for all: like the title of the charts (small, bold, heading color).
    @Test func gleichWieDerTitelDerDiagramme() {
        #expect(stil.contains("font-size: var(--size-sm); font-weight: 700; color: var(--color-heading); }"))
        #expect(stil.contains(".chart .titel { font-weight: 700; fill: var(--color-heading); }"))
    }

    /// In the matrix the cell spacing reaches to the table edge: the table sticks out by it and the caption is indented,
    /// so that it sits above the first column and the cells line up with the content of the slide.
    @Test func beschriftungDerMatrixStehtUeberDerErstenSpalte() {
        #expect(stil.contains("margin: 0 calc(-1 * var(--space-gap)) var(--space-block); }"))
        #expect(stil.contains(".matrix caption { padding-left: var(--space-gap); padding-right: var(--space-gap); }"))
    }

    /// The table cuts nothing off: with a large radius `overflow: hidden` would cut off the start of the caption at the rounded corner.
    @Test func tabelleSchneidetDieBeschriftungNichtAb() {
        let zeile = stil.split(separator: "\n").first { $0.contains("table { border-collapse: separate;") }.map(String.init) ?? ""
        #expect(!zeile.isEmpty && !zeile.contains("overflow"))
    }

    /// The legend at the left edge is not cut off: half of the border of the squares lies outside the SVG.
    @Test func diagrammeSchneidenAmRandNichtAb() {
        #expect(stil.contains(".chart svg { display: block; width: 100%; height: auto; overflow: visible; }"))
    }

    @Test func amEndeStehtSieUnterDerTabelle() {
        #expect(stil.contains("caption:last-child, caption.push-bottom { caption-side: bottom; padding: 0.4em calc(var(--size-md) * 0.6) 0; margin: 0; }"))
    }

    @Test func verschiebbarMitPushKlassen() {
        // The classes shift the text of the caption; the caption remains a table caption.
        #expect(stil.contains("caption.push-center { display: table-caption; width: auto; margin: 0; text-align: center; }"))
        #expect(stil.contains("caption.push-right { display: table-caption; width: auto; margin: 0; text-align: right; }"))
        #expect(stil.contains("caption.push-left { display: table-caption; width: auto; margin: 0; text-align: left; }"))
    }

    @Test func pushLinksUndMitteGibtEsAuchFuerBloecke() {
        #expect(stil.contains(".push-left { display: block; width: fit-content; max-width: 100%; margin-right: auto; }"))
        #expect(stil.contains(".push-center { display: block; width: fit-content; max-width: 100%; margin-left: auto; margin-right: auto; }"))
        let namen = Klassen.katalog.map(\.name)
        for klasse in ["push-left", "push-center", "push-right", "push-bottom"] { #expect(namen.contains(klasse), "\(klasse)") }
        for klasse in ["push-left", "push-center"] { #expect(AgentKontext.systemPrompt.contains(klasse), "\(klasse)") }
    }
}
