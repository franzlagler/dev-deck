import Foundation
import Testing
@testable import DevDeckCore

/// Klassen-Vorschläge im HTML-Editor: Katalog aller Klassen und was an der Cursorstelle passt.
@Suite("Klassen-Vorschläge")
struct KlassenKatalogTests {
    @Test func katalogPasstZumStylesheet() {
        // Jede Klasse im Katalog gibt es im Gerüst oder in der Gestaltung – keine verschwundenen Vorschläge.
        let stil = FolienGeruest.folienStil + Gestaltung.css(fuer: .standard)
        for eintrag in Klassen.katalog {
            #expect(stil.contains(".\(eintrag.name)"), "\(eintrag.name)")
            #expect(!eintrag.beschreibung.isEmpty, "\(eintrag.name)")
        }
        let namen = Klassen.katalog.map(\.name)
        #expect(Set(namen).count == namen.count)
        // Interne Hüllen der Folienart sind keine Vorschläge (ADR 0016).
        for intern in ["title-slide", "section", "statement"] { #expect(!namen.contains(intern), "\(intern)") }
        for stufe in Groessenstufe.allCases { #expect(namen.contains(stufe.klasse)) }
    }

    @Test func gruppeHatDieTokenGruppeDesThemes() {
        // Die Vorschlagsliste zeigt das Symbol der Token-Gruppe im Theme-Editor.
        func gruppe(_ name: String) -> TokenGruppe? { Klassen.katalog.first { $0.name == name }?.tokenGruppe }
        #expect(gruppe("size-xl") == .groessen)
        #expect(gruppe("muted") == .schrift)
        #expect(gruppe("box") == .kaesten)
        #expect(gruppe("flow-horizontal") == .kaesten)
        #expect(gruppe("push-right") == .abstaende)
    }

    @Test func gruppenUndReihenfolge() {
        #expect(Klassen.katalog.first?.name == "columns")
        #expect(Klassen.katalog.first { $0.name == "push-right" }?.gruppe == "Anordnung")
        #expect(Klassen.katalog.first { $0.name == "size-xl" }?.gruppe == "Größen")
    }

    private func vorschlaege(_ s: String) -> (praefix: String, namen: [String])? {
        let cursor = (s as NSString).range(of: "|").location
        let text = (s as NSString).replacingCharacters(in: NSRange(location: cursor, length: 1), with: "")
        guard let v = Klassen.vorschlaege(in: text, cursor: cursor) else { return nil }
        return ((text as NSString).substring(with: v.bereich), v.eintraege.map(\.name))
    }

    @Test func nachDemGetipptenGefiltert() {
        let v = vorschlaege(#"<p class="muted pu|">"#)
        #expect(v?.praefix == "pu")
        #expect(v?.namen == ["push-bottom", "push-right", "push-left", "push-center", "push-middle"])
    }

    @Test func leeresAttributZeigtAlles() {
        let v = vorschlaege(#"<div class="|"></div>"#)
        #expect(v?.praefix == "")
        #expect(v?.namen.count == Klassen.katalog.count)
    }

    @Test func vorhandeneKlassenFehlen() {
        #expect(vorschlaege(#"<p class="muted |">"#)?.namen.contains("muted") == false)
        #expect(vorschlaege(#"<p class='box mu|'>"#)?.namen == ["muted"])
    }

    @Test func nurImClassAttribut() {
        #expect(vorschlaege(#"<p>class="pu|</p>"#) == nil)
        #expect(vorschlaege(#"<p id="pu|">"#) == nil)
        #expect(vorschlaege(#"<p class="muted">pu|</p>"#) == nil)
        #expect(vorschlaege(#"<img alt="class=pu|">"#) == nil)
    }

    @Test func nichtsPasst() {
        #expect(vorschlaege(#"<p class="xyz|">"#)?.namen == [])
    }

    @Test func automatischErstAbEinemZeichen() {
        func automatisch(_ s: String) -> [String]? {
            let cursor = (s as NSString).range(of: "|").location
            let text = (s as NSString).replacingCharacters(in: NSRange(location: cursor, length: 1), with: "")
            return Klassen.vorschlaege(in: text, cursor: cursor, automatisch: true)?.eintraege.map(\.name)
        }
        #expect(automatisch(#"<p class="|">"#) == nil)
        #expect(automatisch(#"<p class="muted |">"#) == nil)
        #expect(automatisch(#"<p class="muted b|">"#) == ["box"])
        // Von Hand (⌥Esc) auch ohne Zeichen.
        #expect(vorschlaege(#"<p class="muted |">"#) != nil)
    }
}

/// Klassen-Referenz: jedes Beispiel ist gültiges, barrierefreies HTML.
@Suite("Klassen-Referenz")
struct KlassenReferenzTests {
    @Test(arguments: Klassen.katalog.map(\.name))
    func beispielOhneBefunde(_ name: String) throws {
        let eintrag = try #require(Klassen.katalog.first { $0.name == name })
        #expect(eintrag.beispiel.contains(name), "Beispiel zeigt \(name)")
        let folie = Klassen.beispielfolie(eintrag)
        #expect(Regelwerk.standard.pruefe(folie).isEmpty, "\(name)")
        #expect(folie.folientitel != nil)
    }

    @Test func beispieleFolgenDerAppSprache() {
        let de = Lokalisierung.$ueberschrieben.withValue("de") { Klassen.katalog.first { $0.name == "box" }!.beispiel }
        let en = Lokalisierung.$ueberschrieben.withValue("en") { Klassen.katalog.first { $0.name == "box" }!.beispiel }
        #expect(de.contains("Inhalt des Kastens"))
        #expect(en.contains("Box content"))
    }
}
