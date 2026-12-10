import Foundation
import Testing
@testable import DevDeckCore

/// Der Regelkatalog für Nutzer: Gruppen, lückenlose Nummern, Prüfart, WCAG-Kriterien (ADR 0032, 0033, 0034).
@Suite("Regelkatalog")
struct RegelInfoTests {
    private var katalog: [RegelInfo] { Regelkatalog.alle }

    @Test func jedeRegelIstBeschrieben() {
        for info in katalog {
            #expect(!info.titel.isEmpty && !info.pruefung.isEmpty && !info.behebung.isEmpty, "\(info.kennung)")
        }
    }

    @Test func jedePruefregelDesRegelwerksStehtImKatalog() {
        #expect(Set(RegelID.allCases) == Set(Regelwerk.standard.regeln.map(\.id)))
        for id in RegelID.allCases { #expect(Regelkatalog.info(kennung: id.rawValue)?.id == id, "\(id.rawValue)") }
    }

    @Test func kennungenSindEindeutig() {
        #expect(Set(katalog.map(\.kennung)).count == katalog.count)
    }

    @Test func jedeRegelHatEinSymbol() {
        for info in katalog { #expect(!info.symbol.isEmpty && info.symbol != "checklist", "\(info.kennung)") }
    }

    @Test func regelnZumAufbauDerAppStehenNichtAufDerSeite() {
        // Bausteine, Folienart und Bewegung prüft die App weiter, sie stehen aber nicht auf der Seite (ADR 0038).
        let kennungen = katalog.map(\.kennung)
        #expect(!kennungen.contains(RegelID.bausteine.rawValue) && !kennungen.contains(RegelID.folienart.rawValue))
        #expect(RegelID.bausteine.info.titel == "Bausteine passend verwenden")
        #expect(!Regelkatalog.istGelistet(.bausteine) && !Regelkatalog.istGelistet(.folienart))
        #expect(Regelkatalog.istGelistet(.textalternative))
        #expect(RegelGruppe.allCases.map(\.name) == ["Struktur", "Bilder und Medien", "Farbe und Kontrast", "Sprache und Links"])
        #expect(!kennungen.contains(RegelID.bewegung.rawValue) && !kennungen.contains("blitzen"))
        #expect(RegelID.bewegung.info.titel == "Bewegung")
    }

    @Test func gruppenSindZusammenhaengend() {
        // Alle Regeln einer Gruppe stehen beieinander, in der Reihenfolge der Gruppen.
        let reihenfolge = katalog.map(\.gruppe).reduce(into: [RegelGruppe]()) { if $0.last != $1 { $0.append($1) } }
        #expect(reihenfolge == RegelGruppe.allCases.filter { g in katalog.contains { $0.gruppe == g } })
        #expect(Set(reihenfolge).count == reihenfolge.count)
        #expect(RegelGruppe.allCases.allSatisfy { g in katalog.contains { $0.gruppe == g } })
    }

    @Test func pruefartPasstZuStufenUndPruefung() {
        for info in katalog {
            switch info.pruefart {
            case .selbst: #expect(info.id == nil && info.stufen.isEmpty, "\(info.kennung)")
            case .automatisch, .teilweise: #expect(info.id != nil && !info.stufen.isEmpty, "\(info.kennung)")
            }
        }
        #expect(katalog.contains { $0.pruefart == .selbst })
        #expect(Regelkatalog.info(kennung: RegelID.textAufBild.rawValue)?.stufen == [.zuPruefen])
        #expect(Regelkatalog.info(kennung: RegelID.textalternative.rawValue)?.stufen == [.verstoss])
        #expect(Regelkatalog.info(kennung: RegelID.absaetze.rawValue)?.pruefart == .teilweise)
    }

    @Test func kriterienMitNummerStufeUndLink() {
        for info in katalog {
            for k in info.kriterien {
                #expect(k.nummer.wholeMatch(of: /\d\.\d\.\d+/) != nil, "\(k.nummer)")
                #expect(["A", "AA", "AAA"].contains(k.stufe), "\(k.nummer)")
                #expect(k.url.scheme == "https" && k.url.host == "www.w3.org", "\(k.nummer)")
            }
        }
    }

    @Test func zuordnungZuWCAG() {
        func nummern(_ id: RegelID) -> [String] { id.info.kriterien.map(\.nummer) }
        #expect(nummern(.textalternative) == ["1.1.1"])
        #expect(nummern(.folientitel) == ["2.4.6", "1.3.1"])
        #expect(nummern(.lesereihenfolge) == ["1.3.2"])
        #expect(Regelkatalog.info(kennung: "farbe-nicht-allein")?.kriterien.map(\.nummer) == ["1.3.3", "1.4.1"])
        #expect(RegelID.folienart.info.kriterien.isEmpty)
    }

    @Test func englischeTexte() {
        for info in katalog {
            let de = Lokalisierung.$ueberschrieben.withValue("de") { Regelkatalog.info(kennung: info.kennung)! }
            let en = Lokalisierung.$ueberschrieben.withValue("en") { Regelkatalog.info(kennung: info.kennung)! }
            if info.id != .video { #expect(de.titel != en.titel, "Titel \(info.kennung)") }
            #expect(de.pruefung != en.pruefung, "Prüfung \(info.kennung)")
            #expect(de.behebung != en.behebung, "Behebung \(info.kennung)")
            for (d, e) in zip(de.kriterien, en.kriterien) { #expect(d.name != e.name, "Kriterium \(d.nummer)") }
        }
        for g in RegelGruppe.allCases {
            let de = Lokalisierung.$ueberschrieben.withValue("de") { g.name }
            let en = Lokalisierung.$ueberschrieben.withValue("en") { g.name }
            #expect(de != en, "Gruppe \(g)")
        }
        for p in [Pruefart.automatisch, .teilweise, .selbst] {
            #expect(Lokalisierung.$ueberschrieben.withValue("de") { p.name } != Lokalisierung.$ueberschrieben.withValue("en") { p.name })
        }
    }
}
