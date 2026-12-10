import Foundation
import Testing
@testable import DevDeckCore

/// Bereich „Diagramme“ im Theme: Form der Hilfslinien, Enden nach dem Radius (ADR 0043).
@Suite("Gestaltung der Diagramme")
struct DiagrammeGestaltungTests {
    private func css(_ gestaltung: [String: String] = [:], radius: String = "12px") -> String {
        var theme = Theme(name: "T", gestaltung: gestaltung)
        theme.werte["radius"] = radius
        return Gestaltung.css(fuer: theme)
    }

    @Test func nulllinieFolgtDemRadius() {
        #expect(css().contains(".chart .nulllinie { stroke-linecap: round; }"))
        #expect(css(radius: "0px").contains(".chart .nulllinie { stroke-linecap: butt; }"))
    }

    @Test func optionImSchema() {
        let option = GestaltungsSchema.option("chart-grid")
        #expect(option?.bereich == "Diagramme")
        #expect(option?.beschriftung == "Hilfslinien")
        #expect(option?.auswahl.map(\.wert) == ["none", "dots", "dashes", "solid"])
        #expect(option?.standardwert == "dots")
        #expect(GestaltungsSchema.bereiche.last == "Diagramme")
    }

    @Test func punkteSindRundBeiRadius() {
        #expect(css().contains(".chart .gitter { stroke-dasharray: 0 calc(min(var(--line-width), 2px) * 4); stroke-linecap: round; }"))
    }

    @Test func punkteSindEckigOhneRadius() {
        #expect(css(radius: "0px").contains(".chart .gitter { stroke-dasharray: min(var(--line-width), 2px) calc(min(var(--line-width), 2px) * 3); stroke-linecap: butt; }"))
    }

    @Test func striche() {
        #expect(css(["chart-grid": "dashes"]).contains(".chart .gitter { stroke-dasharray: calc(min(var(--line-width), 2px) * 3) calc(min(var(--line-width), 2px) * 4); stroke-linecap: round; }"))
        #expect(css(["chart-grid": "dashes"], radius: "0px").contains("stroke-linecap: butt; }"))
    }

    @Test func durchgezogenUndKeine() {
        #expect(css(["chart-grid": "solid"]).contains(".chart .gitter { stroke-dasharray: none; }"))
        #expect(css(["chart-grid": "none"]).contains(".chart .gitter { display: none; }"))
    }

    @Test func musterfolieZeigtEinDiagramm() {
        let slide = GestaltungsSchema.musterfolie(fuer: "Diagramme")
        #expect(slide.html.contains("chart-bar"))
        #expect(Regelwerk.standard.pruefe(slide).isEmpty)
        #expect(FolienGeruest.inhalt(fuer: slide, schritt: nil, sprache: "de").contains("<svg"))
    }

    @Test func englischeNamen() {
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(GestaltungsSchema.bereichName("Diagramme") == "Charts")
            #expect(GestaltungsSchema.option("chart-grid")?.titel == "Grid lines")
            #expect(GestaltungsSchema.option("chart-grid")?.auswahl.map(\.titel) == ["None", "Dots", "Dashes", "Solid"])
        }
    }

    @Test func standardThemeHatKeineNeuenKontrastbefunde() {
        #expect(Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [])).isEmpty)
    }
}
