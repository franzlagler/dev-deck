import Testing
@testable import DevDeckCore

@Suite("Aufzählungen")
struct ListenTests {
    private let stil = FolienGeruest.folienStil

    @Test func zeichenBuendigMitDemTitelUndHaengenderEinzug() {
        #expect(stil.contains("list-style: none; padding-left: 0;"))
        #expect(stil.contains("position: relative; padding-left: 1.1em;"))
        #expect(stil.contains(#"content: "•" / ""; position: absolute; left: 0;"#))
    }

    @Test func nummernZaehlenSelbst() {
        #expect(stil.contains("counter-reset: liste;"))
        #expect(stil.contains(#"content: counter(liste) "." / ""; position: absolute; left: 0;"#))
    }

    @Test func verschachtelteEbenenHabenEigeneZeichen() {
        #expect(stil.contains(#"content: "◦" / """#))
        #expect(stil.contains(#"content: "▪" / """#))
    }

    @Test func bausteineUndAgendaBehaltenIhrAussehen() {
        #expect(stil.contains(":not(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid, .hierarchy, .agenda, .columns, .columns-2-1, .columns-1-2, .hierarchy *)"))
    }

    @Test func zeichenWerdenNichtVorgelesen() {
        for treffer in stil.matches(of: /content: [^;]*;/) where treffer.0.contains("•") || treffer.0.contains("counter(liste)") {
            #expect(treffer.0.contains(#"/ """#), "\(treffer.0)")
        }
    }
}
