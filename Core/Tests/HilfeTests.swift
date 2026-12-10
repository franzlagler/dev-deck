import Foundation
import Testing
@testable import DevDeckCore

/// Help window (Help ▸ Dev Deck Hilfe): chapters and shortcuts as data of the business logic (ADR 0052).
@Suite("Help")
struct HilfeTests {
    @Test func dreiKapitelInDieserReihenfolge() {
        #expect(Hilfe.kapitel.map(\.id) == ["erste-schritte", "folienarten", "kurzbefehle"])
        #expect(Hilfe.kapitel.map(\.titel) == ["Erste Schritte", "Folienarten", "Kurzbefehle"])
        #expect(Set(Hilfe.kapitel.map(\.symbol)).count == 3)
    }

    @Test func jedesTextKapitelHatAbschnitteMitText() {
        for kapitel in Hilfe.kapitel where kapitel.id != "kurzbefehle" {
            #expect(kapitel.abschnitte.count >= 4, "\(kapitel.id)")
            for abschnitt in kapitel.abschnitte {
                #expect(!abschnitt.ueberschrift.isEmpty && abschnitt.text.count > 40, "\(abschnitt.ueberschrift)")
            }
        }
        // The shortcuts chapter consists of the table.
        #expect(Hilfe.kapitel.first { $0.id == "kurzbefehle" }?.abschnitte.isEmpty == true)
    }

    @Test func dieSprachederFachsprache() {
        // Glossary: never „Template“, „Master“, „Folientyp“ and the other words under _Avoid_.
        let text = Hilfe.kapitel.flatMap { [$0.titel] + $0.abschnitte.flatMap { [$0.ueberschrift, $0.text] } }.joined(separator: " ")
        for verboten in ["Template", "Master", "Folientyp", "Warnung", "Zu prüfen"] {
            #expect(!text.contains(verboten), "\(verboten)")
        }
        // Terms of the glossary are included.
        for begriff in ["Theme", "Befunde", "Hinweis", "Verstoß", "gerahmt", "Folienart"] { #expect(text.contains(begriff), "\(begriff)") }
    }

    @Test func exportHatEinenKurzbefehlWieImMenue() {
        // The menu has „Exportieren …“ (⇧⌘E); you choose format and kind in the window, not with two shortcuts.
        let export = Hilfe.kurzbefehle.first { $0.name == "Exportieren" }
        #expect(export?.befehle.map(\.name) == ["Exportieren …"])
        #expect(export?.befehle.map(\.tasten) == ["⇧⌘E"])
    }

    @Test func dieTastenBeimPraesentierenStehenInDerHilfe() {
        let abschnitt = Hilfe.kapitel.flatMap(\.abschnitte).first { $0.ueberschrift == "Tasten beim Präsentieren" }
        let text = abschnitt?.text ?? ""
        for taste in ["Leertaste", "Pos1", "Ende", "Esc", "B schaltet", "V startet", "P zeigt", "S die", "Eingabetaste"] {
            #expect(text.contains(taste), "\(taste)")
        }
    }

    @Test func dieFernbedienungStehtInDerHilfe() {
        let text = Hilfe.kapitel.flatMap { $0.abschnitte.map(\.text) }.joined(separator: " ")
        #expect(text.contains("Fernbedienung") && text.contains("iPhone"))
        #expect(text.contains("Exportieren … (⇧⌘E)"))
    }

    @Test func kurzbefehleSindEindeutigUndVollstaendig() {
        let gruppen = Hilfe.kurzbefehle
        #expect(gruppen.map(\.name) == ["Folie", "Einfügen", "Inspektor", "Format", "Abspielen", "Exportieren", "Im HTML-Feld", "Hilfe"])
        let alle = gruppen.flatMap(\.befehle)
        #expect(Set(alle.map(\.name)).count == alle.count)
        #expect(Set(alle.map(\.tasten)).count == alle.count, "Ein Kurzbefehl gehört nur einer Aktion")
        for befehl in alle {
            #expect(befehl.tasten.contains("⌘") || befehl.tasten.contains("⌃"), "\(befehl.name)")
        }
        let nach = Dictionary(uniqueKeysWithValues: alle.map { ($0.name, $0.tasten) })
        #expect(nach["Neue Folie …"] == "⌥⌘N")
        #expect(nach["Element …"] == "⌥⌘E")
        #expect(nach["Präsentieren"] == "⌥⌘P")
        #expect(nach["Exportieren …"] == "⇧⌘E")
        #expect(nach["Klassen nachschlagen"] == "⌥⌘R")
        #expect(nach["Dev Deck Hilfe"] == "⇧⌘/")
    }

    @Test func englisch() {
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(Hilfe.kapitel.map(\.titel) == ["Getting started", "Slide types", "Keyboard shortcuts"])
            #expect(Hilfe.kurzbefehle.first?.name == "Slide")
        }
    }
}
