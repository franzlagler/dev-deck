import Testing
@testable import DevDeckCore

/// Bilder und Videos passen sich in den Platz der Folie ein, ohne überzulaufen oder hochskaliert zu werden.
@Suite("Medien einpassen")
struct MedienEinpassenTests {
    private let stil = FolienGeruest.folienStil
    private let behaelter = ":is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *)"

    @Test func nurMitMedienWirdDieFolieZurSpalte() {
        #expect(stil.contains("\(behaelter):has(> figure, > img:not(.background), > video) { display: flex; flex-direction: column; min-height: 0; }"))
    }

    @Test func medienSchrumpfenNurUndBehaltenIhrSeitenverhaeltnis() {
        #expect(stil.contains("\(behaelter) > figure { flex: 0 1 auto; min-height: 0; display: flex; flex-direction: column; align-items: flex-start; }"))
        #expect(stil.contains("\(behaelter) > figure > :is(img, video), \(behaelter) > :is(img:not(.background), video) { flex: 0 1 auto; min-height: 0; max-width: 100%; object-fit: contain; align-self: flex-start; }"))
    }

    @Test func bildunterschriftBleibtSichtbar() {
        #expect(stil.contains("\(behaelter) > figure > figcaption { flex: none; }"))
    }

    @Test func spaltenBegrenzenIhreHoehe() {
        #expect(stil.contains("section[aria-roledescription] > :is(.columns, .columns-2-1, .columns-1-2) { flex: 1; min-height: 0; grid-auto-rows: minmax(0, 1fr); margin: 0; }"))
    }
}
