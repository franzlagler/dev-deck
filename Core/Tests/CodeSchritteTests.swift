import Testing
@testable import DevDeckCore

@Suite("Code-Schritte")
struct CodeSchritteTests {
    @Test func angabeLesen() throws {
        let s = try CodeSchritte.lies("2 | 3-5 | 7, 9")
        #expect(s == [[2], [3, 4, 5], [7, 9]])
    }

    @Test func leerzeichenSindEgal() throws {
        #expect(try CodeSchritte.lies("1|2-3") == [[1], [2, 3]])
        #expect(try CodeSchritte.lies("") == [])
    }

    @Test func ungueltigeAngaben() {
        #expect(throws: CodeSchritte.Fehler.self) { try CodeSchritte.lies("a") }
        #expect(throws: CodeSchritte.Fehler.self) { try CodeSchritte.lies("5-3") }
        #expect(throws: CodeSchritte.Fehler.self) { try CodeSchritte.lies("0") }
        #expect(throws: CodeSchritte.Fehler.self) { try CodeSchritte.lies("2 || 3") }
    }

    @Test func angabeSchreibenFasstBereicheZusammen() {
        #expect(CodeSchritte.angabe([[2], [3, 4, 5], [7, 9], [10, 11, 13]]) == "2 | 3-5 | 7, 9 | 10-11, 13")
    }

    @Test func beschreibungFuerScreenreader() {
        #expect(CodeSchritte.beschreibung([3]) == "Zeile 3")
        #expect(CodeSchritte.beschreibung([3, 4, 5]) == "Zeilen 3 bis 5")
        #expect(CodeSchritte.beschreibung([7, 9]) == "Zeilen 7 und 9")
        #expect(CodeSchritte.beschreibung([1, 2, 5]) == "Zeilen 1 bis 2 und 5")
    }

    @Test func schritteEinerSlideUeberMehrereBloecke() {
        let slide = Slide(id: "s", html: """
        <h2>T</h2>
        <pre><code class="language-swift" data-steps="1 | 2">a
        b</code></pre>
        <pre><code data-steps="3">x
        y
        z</code></pre>
        <pre><code>ohne</code></pre>
        """)
        let schritte = CodeSchritte.schritte(in: slide)
        #expect(schritte.count == 3)
        #expect(schritte.map(\.block) == [0, 0, 1])
        #expect(schritte.map(\.zeilen) == [[1], [2], [3]])
    }

    @Test func schrittfehlerFuerUnbekannteZeilenUndFalscheAngaben() {
        let slide = Slide(id: "s", html: """
        <h2>T</h2>
        <pre><code data-steps="2 | 12">a
        b</code></pre>
        <pre><code data-steps="x">c</code></pre>
        """)
        let fehler = CodeSchritte.fehler(in: slide)
        #expect(fehler.count == 2)
        #expect(fehler[0].meldung.contains("12"))
        #expect(fehler[0].meldung.contains("2 Zeilen"))
        #expect(fehler[1].meldung.contains("„x“"))
        #expect(fehler.allSatisfy { $0.slideID == "s" })
    }

    @Test func schrittfehlerSindKeineBefunde() {
        let slide = Slide(id: "s", html: #"<h2>T</h2><pre><code data-steps="9">a</code></pre>"#)
        #expect(Regelwerk.standard.pruefe(slide).isEmpty)
        #expect(!CodeSchritte.fehler(in: slide).isEmpty)
    }
}

@Suite("Code-Schritte im Gerüst")
struct CodeSchritteGeruestTests {
    private let html = """
    <h2>T</h2>
    <pre><code class="language-swift" data-steps="2 | 1, 3">/* Kommentar
    über zwei Zeilen */
    let x = 1</code></pre>
    """

    private func dokument(schritt: Int?) -> String {
        let slide = Slide(id: "s", html: html)
        return FolienGeruest.dokument(fuer: slide, in: Deck(sprache: "de", slides: [slide]), schritt: schritt)
    }

    @Test func ohneSchrittNichtsHervorgehoben() {
        let d = dokument(schritt: nil)
        #expect(!d.contains("line highlighted"))
        #expect(d.contains(#"<span class="line">"#))
    }

    @Test func schrittEinsHebtZeileZweiHervor() {
        let zeilen = zeilenAus(dokument(schritt: 1))
        #expect(zeilen.map(\.hervorgehoben) == [false, true, false])
    }

    @Test func schrittZweiHebtZeilenEinsUndDreiHervor() {
        let zeilen = zeilenAus(dokument(schritt: 2))
        #expect(zeilen.map(\.hervorgehoben) == [true, false, true])
    }

    @Test func zeilenTextBleibtErhaltenUndSpansSindAusgeglichen() {
        let zeilen = zeilenAus(dokument(schritt: 1))
        #expect(zeilen.map(\.text) == ["/* Kommentar", "über zwei Zeilen */", "let x = 1"])
        // Der Kommentar wird pro Zeile geschlossen und wieder geöffnet.
        #expect(zeilen[0].html.contains("hljs-comment") && zeilen[1].html.contains("hljs-comment"))
    }

    @Test func hervorhebungNutztAkzentUndSchriftstaerke() {
        let d = dokument(schritt: 1)
        #expect(d.contains(".line.highlighted"))
        #expect(d.contains("var(--color-accent)"))
        #expect(d.contains("font-weight: 700"))
    }

    @Test func aufeinanderfolgendeZeilenHabenEinenDurchgehendenBalken() {
        // Zeilen 3 und 4 hervorgehoben: ein Balken, der erst an der letzten Zeile endet und nur dort unten abgerundet ist.
        let d = dokument(schritt: 1)
        #expect(d.contains(".line.highlighted:has(+ .line.highlighted)::before { bottom: 0; border-bottom-left-radius: 0; border-bottom-right-radius: 0; }"))
        #expect(d.contains(".line.highlighted + .line.highlighted::before { top: 0; border-top-left-radius: 0; border-top-right-radius: 0; }"))
    }

    @Test func balkenSitztImInnenabstandMitRadiusDesThemes() {
        // Der Balken liegt im Innenabstand des Code-Blocks, nicht am Rand: Ein dicker Rahmen oder ein Rahmen in Akzent verschluckt ihn so nicht.
        let d = dokument(schritt: 1)
        #expect(d.contains(".line { display: block; margin: 0 -0.8em; padding: 0 0.8em; min-height: 1.4em; position: relative; }"))
        #expect(d.contains(#".line.highlighted::before { content: ""; position: absolute; left: 0.2em; top: 0.1em; bottom: 0.1em; width: min(calc(var(--line-width) * 2.5), 0.35em); border-radius: min(var(--radius-small), 0.175em); background: var(--color-accent); }"#))
        #expect(d.contains(".line.highlighted { font-weight: 700; }"))
        #expect(!d.contains("inset 6px 0 0"))
    }

    /// Liest die Zeilen-Spans aus dem gerenderten Dokument.
    private func zeilenAus(_ dokument: String) -> [(text: String, hervorgehoben: Bool, html: String)] {
        HTMLFragment(dokument).alleElemente
            .filter { $0.name == "span" && ($0.attribut("class") ?? "").split(separator: " ").contains("line") }
            .map { e in
                (e.text, (e.attribut("class") ?? "").contains("highlighted"),
                 e.alleNachfahren.map { $0.attribut("class") ?? "" }.joined(separator: " "))
            }
    }
}
