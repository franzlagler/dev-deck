import Foundation
import Testing
@testable import DevDeckCore

/// Beschriftung (`<caption>`) von Tabellen, auch von Matrix und Vergleich: links als Standard, per Klasse verschiebbar,
/// am Ende der Tabelle unter ihr (ADR 0048).
@Suite("Beschriftung von Tabellen")
struct TabellenBeschriftungTests {
    private let stil = FolienGeruest.folienStil

    @Test func linksIstDerStandard() {
        #expect(stil.contains("caption { text-align: left; padding: 0 calc(var(--size-md) * 0.6) 0.4em;"))
    }

    /// Eine Beschriftung für alle: so wie der Titel der Diagramme (klein, fett, Überschriftenfarbe).
    @Test func gleichWieDerTitelDerDiagramme() {
        #expect(stil.contains("font-size: var(--size-sm); font-weight: 700; color: var(--color-heading); }"))
        #expect(stil.contains(".chart .titel { font-weight: 700; fill: var(--color-heading); }"))
    }

    /// Bei der Matrix reicht der Zellabstand bis an den Tabellenrand: Die Tabelle ragt um ihn hinaus und die Beschriftung rückt ein,
    /// sodass sie über der ersten Spalte steht und die Zellen mit dem Inhalt der Folie abschließen.
    @Test func beschriftungDerMatrixStehtUeberDerErstenSpalte() {
        #expect(stil.contains("margin: 0 calc(-1 * var(--space-gap)) var(--space-block); }"))
        #expect(stil.contains(".matrix caption { padding-left: var(--space-gap); padding-right: var(--space-gap); }"))
    }

    /// Die Tabelle schneidet nichts ab: `overflow: hidden` risse bei großem Radius den Anfang der Beschriftung an der runden Ecke ab.
    @Test func tabelleSchneidetDieBeschriftungNichtAb() {
        let zeile = stil.split(separator: "\n").first { $0.contains("table { border-collapse: separate;") }.map(String.init) ?? ""
        #expect(!zeile.isEmpty && !zeile.contains("overflow"))
    }

    /// Die Legende am linken Rand wird nicht abgeschnitten: Der Rahmen der Kästchen liegt zur Hälfte außerhalb des SVG.
    @Test func diagrammeSchneidenAmRandNichtAb() {
        #expect(stil.contains(".chart svg { display: block; width: 100%; height: auto; overflow: visible; }"))
    }

    @Test func amEndeStehtSieUnterDerTabelle() {
        #expect(stil.contains("caption:last-child, caption.push-bottom { caption-side: bottom; padding: 0.4em calc(var(--size-md) * 0.6) 0; margin: 0; }"))
    }

    @Test func verschiebbarMitPushKlassen() {
        // Die Klassen schieben den Text der Beschriftung; die Beschriftung bleibt eine Tabellenbeschriftung.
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
