import Foundation
import Testing
@testable import DevDeckCore

/// Die Größen im Theme-Editor zeigen, was sie bewirken: alle Stufen in echter Größe, von oben nach unten, mit ihrer Verwendung –
/// auf einer Folie, wenn sie passt, sonst auf zwei. Dazu die Codegröße.
@Suite("Anzeige der Größen")
struct GroessenAnzeigeTests {
    private func theme(basis: String = "40px", verhaeltnis: String = "1.25", code: String = "0.8") -> Theme {
        Theme(name: "T", werte: ["size-base": basis, "size-scale": verhaeltnis, "size-code": code])
    }
    private func folien(_ t: Theme) -> [Slide] { TokenGruppe.groessen.musterfolien(fuer: t) }

    @Test func ausgewogenPasstAufEineFolie() throws {
        let f = folien(theme())
        #expect(f.count == 1 && f[0].id == "groessen")
        for stufe in Groessenstufe.allCases { #expect(f[0].html.contains(stufe.klasse), "\(stufe)") }
        #expect(Regelwerk.standard.pruefe(f[0]).isEmpty)
    }

    @Test func dezentUndDeutlichPassenAuchAufEineFolie() {
        #expect(folien(theme(verhaeltnis: "1.2")).count == 1)
        #expect(folien(theme(verhaeltnis: "1.333")).count == 1)
    }

    @Test func kraeftigPasstNichtUndTeiltSichAufZweiFolien() {
        let f = folien(theme(verhaeltnis: "1.5"))
        #expect(f.map(\.id) == ["groessen-gross", "groessen-klein"])
        #expect(f[0].html.contains("size-4xl") && f[0].html.contains("size-3xl") && !f[0].html.contains("size-md"))
        for stufe in [Groessenstufe.xxl, .xl, .lg, .md, .sm] { #expect(f[1].html.contains(stufe.klasse), "\(stufe)") }
        #expect(!f[1].html.contains("size-4xl"))
        for folie in f { #expect(Regelwerk.standard.pruefe(folie).isEmpty, "\(folie.id)") }
    }

    @Test func derBedarfRichtetSichNachDemTheme() {
        let klein = TokenGruppe.groessen.benoetigteHoehe(theme(verhaeltnis: "1.25"))
        let gross = TokenGruppe.groessen.benoetigteHoehe(theme(verhaeltnis: "1.5"))
        let frei = Double(FolienGeruest.hoehe - 2 * 96)
        #expect(klein < frei && gross > frei)
    }

    @Test func eineGroessereGrundgroesseTeiltAuch() {
        #expect(folien(theme(basis: "56px")).count == 2)
    }

    @Test func langeStufenBekommenKuerzereTexteWennDieBreiteNichtReicht() throws {
        let ausgewogen = try #require(folien(theme()).first).html
        let kraeftig = try #require(folien(theme(verhaeltnis: "1.5")).first).html
        // Bei 1,25 steht „42 % weniger“, bei 1,5 passt nur die Zahl allein.
        #expect(ausgewogen.contains("42 % weniger"))
        #expect(!kraeftig.contains("weniger") && kraeftig.contains("42 %"))
    }

    @Test func jedeZeileHatDieVerwendungLinks() throws {
        let html = try #require(folien(theme()).first).html
        for rolle in ["Große Zahl", "Titelfolie", "Folientitel", "Überschrift", "Untertitel", "Text", "Quelle"] {
            #expect(html.contains(rolle), "\(rolle)")
        }
        // Links steht die Stufe über der Verwendung, rechtsbündig und mittig zur Zeile.
        for stufe in Groessenstufe.allCases { #expect(html.contains(">\(stufe.rawValue)</strong><br>"), "\(stufe)") }
        #expect(html.contains("align-items: center") && html.contains("text-align: right"))
        // Eine einzige Linie trennt die linke Spalte vom Text, über die ganze Höhe – kein Rand je Zeile, der abbräche.
        #expect(html.components(separatedBy: "linear-gradient(var(--color-box-border)").count == 2)
        #expect(!html.contains("border-right"))
        #expect(!html.contains("margin-bottom"))
    }

    @Test func codegroesseMitUntergrenze() {
        #expect(theme().codegroesse.px == 32 && !theme().codegroesse.amMinimum)
        // Bei kleiner Grundgröße greift die Untergrenze von 24 px.
        let klein = theme(basis: "30px", code: "0.6").codegroesse
        #expect(klein.px == 24 && klein.amMinimum)
    }
}
