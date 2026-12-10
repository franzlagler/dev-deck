import Foundation
import Testing
@testable import DevDeckCore

/// Cycle, matrix, pyramid and comparison: Bausteine made of lists and tables (ADR 0041).
@Suite("Neue Bausteine")
struct NeueBausteineTests {
    private let de = Deck(sprache: "de", slides: [])
    private let en = Deck(sprache: "en", slides: [])
    private let neu: [FolienElement] = [.zyklus, .matrix, .pyramide, .vergleich]

    @Test func inDerGalerieUnterBausteine() {
        #expect(neu.map(\.name) == ["Zyklus", "Matrix", "Pyramide", "Vergleich"])
        for element in neu { #expect(element.gruppe == "Bausteine", "\(element.name)") }
        #expect(FolienElement.allCases.filter { $0.gruppe == "Bausteine" }.count == 9)
        #expect(neu.allSatisfy { !$0.brauchtDialog })
    }

    @Test func zyklusIstEineGeordneteListe() {
        let html = FolienElement.zyklus.html(in: de)!
        let liste = HTMLFragment(html).wurzel.kinder("ol").first
        #expect(liste?.attribut("class") == "cycle")
        #expect(liste?.kinder("li").count == 3)
    }

    @Test func pyramideIstEineGeordneteListeVonObenNachUnten() {
        let liste = HTMLFragment(FolienElement.pyramide.html(in: de)!).wurzel.kinder("ol").first
        #expect(liste?.attribut("class") == "pyramid")
        #expect(liste?.kinder("li").count == 3)
    }

    @Test func matrixIstEineTabelleMitAchsenkoepfen() {
        let tabelle = HTMLFragment(FolienElement.matrix.html(in: de)!).wurzel.kinder("table").first
        #expect(tabelle?.attribut("class") == "matrix")
        #expect(tabelle?.kinder("caption").count == 1)
        #expect(tabelle?.nachfahren("th").filter { $0.attribut("scope") == "col" }.count == 2)
        #expect(tabelle?.nachfahren("th").filter { $0.attribut("scope") == "row" }.count == 2)
        #expect(tabelle?.nachfahren("td").filter { !$0.normalisierterText.isEmpty }.count == 4)
    }

    @Test func vergleichIstEineTabelleMitKoepfen() {
        let tabelle = HTMLFragment(FolienElement.vergleich.html(in: de)!).wurzel.kinder("table").first
        #expect(tabelle?.attribut("class") == "comparison")
        #expect(tabelle?.kinder("caption").count == 1)
        #expect(tabelle?.nachfahren("th").filter { $0.attribut("scope") == "col" }.count == 2)
        #expect(tabelle?.nachfahren("th").filter { $0.attribut("scope") == "row" }.count == 2)
    }

    @Test(arguments: [FolienElement.zyklus, .matrix, .pyramide, .vergleich])
    func ohneBefundeInBeidenSprachen(_ element: FolienElement) {
        for deck in [de, en] {
            let slide = Slide(id: "s", html: "<h2>T</h2>\n" + element.html(in: deck)!)
            #expect(Regelwerk.standard.pruefe(slide).isEmpty, "\(element.name) \(deck.sprache)")
        }
    }

    @Test func englischePlatzhalter() {
        #expect(FolienElement.matrix.html(in: en)!.contains("Low effort"))
        #expect(FolienElement.vergleich.html(in: en)!.contains("Option A"))
        #expect(FolienElement.pyramide.html(in: en)!.contains("Base"))
    }

    @Test func suchwoerter() {
        #expect(FolienElement.suche("cycle").contains(.zyklus))
        #expect(FolienElement.suche("2x2").contains(.matrix))
        #expect(FolienElement.suche("pyramid").contains(.pyramide))
        #expect(FolienElement.suche("comparison").contains(.vergleich))
    }

    @Test func klassenImKatalog() {
        let namen = Klassen.katalog.map(\.name)
        for klasse in ["cycle", "pyramid", "matrix", "comparison"] {
            #expect(namen.contains(klasse), "\(klasse)")
            #expect(Klassen.katalog.first { $0.name == klasse }?.gruppe == "Bausteine")
        }
    }

    @Test func stylesheetKenntDieBausteine() {
        let stil = FolienGeruest.folienStil
        for muster in [".cycle", ".pyramid", ".matrix", ".comparison", ".cycle::after", ":nth-last-child(2)"] {
            #expect(stil.contains(muster), "\(muster)")
        }
        // As boxes in the Theme: background and border apply to them too.
        #expect(Klassen.kastenListenSelektor.contains(".cycle"))
        #expect(Klassen.kastenListenSelektor.contains(".pyramid"))
        // Their lists do not draw bullets of their own.
        #expect(stil.contains(".pyramid, .agenda") || stil.contains(".cycle, .pyramid"))
    }

    @Test func allePfeileSindDerselbeGezeichneteBlockpfeil() {
        // One arrow for everything: traced after the bold system arrow (shaft 0.119 em, tip 0.62 em wide), as a shape with clip-path.
        // Flow horizontal and vertical, the arrows in the cycle and its return path share stroke width (--strich) and tip (--halb).
        let stil = FolienGeruest.folienStil
        #expect(stil.contains("--strich: 0.12em") && stil.contains("--halb: 0.31em"))
        #expect(!stil.contains("--kopf") && !stil.contains("--flanke") && !stil.contains("--breite"))
        // Horizontal (flow and cycle), vertical (flow) and upward (return path): one polygon each made of shaft and open tip.
        let v = "calc(var(--strich) * 1.4142)"
        #expect(stil.contains("clip-path: polygon(0 calc(var(--halb) - var(--strich) / 2), calc(100% - \(v) - var(--strich) / 2) calc(var(--halb) - var(--strich) / 2), calc(100% - \(v) - var(--halb)) 0, calc(100% - var(--halb)) 0, 100% var(--halb), calc(100% - var(--halb)) calc(2 * var(--halb)), calc(100% - \(v) - var(--halb)) calc(2 * var(--halb)), calc(100% - \(v) - var(--strich) / 2) calc(var(--halb) + var(--strich) / 2), 0 calc(var(--halb) + var(--strich) / 2));"))
        #expect(stil.contains("clip-path: polygon(calc(var(--halb) - var(--strich) / 2) 0, calc(var(--halb) - var(--strich) / 2) calc(100% - \(v) - var(--strich) / 2), 0 calc(100% - \(v) - var(--halb)), 0 calc(100% - var(--halb)), var(--halb) 100%, calc(2 * var(--halb)) calc(100% - var(--halb)), calc(2 * var(--halb)) calc(100% - \(v) - var(--halb)), calc(var(--halb) + var(--strich) / 2) calc(100% - \(v) - var(--strich) / 2), calc(var(--halb) + var(--strich) / 2) 0);"))
        #expect(stil.contains("clip-path: polygon(calc(var(--halb) - var(--strich) / 2) 100%, calc(var(--halb) - var(--strich) / 2) calc(\(v) + var(--strich) / 2), 0 calc(\(v) + var(--halb)), 0 var(--halb), var(--halb) 0, calc(2 * var(--halb)) var(--halb), calc(2 * var(--halb)) calc(\(v) + var(--halb)), calc(var(--halb) + var(--strich) / 2) calc(\(v) + var(--strich) / 2), calc(var(--halb) + var(--strich) / 2) 100%);"))
        #expect(!stil.contains("content: \"▲\""))
    }

    @Test func zyklusRueckwegLiegtMitSchaftAufDerLinie() {
        // The shaft of the return-path arrow and the line have the same center (--mitte) and width (--strich): they cannot drift
        // apart. The line is an inner shadow, not a border: WebKit rounds borders to whole pixels.
        let stil = FolienGeruest.folienStil
        #expect(stil.contains("left: calc(var(--mitte) - var(--halb)); width: calc(2 * var(--halb));"))
        #expect(stil.contains("box-shadow: inset 0 0 0 var(--strich) var(--color-border)"))
        #expect(stil.contains("clip-path: inset(var(--strich) 0 0 0)"))
        // Space below the boxes; the arrows between the boxes stay centered in the box, with the border as offset.
        #expect(stil.contains("padding-bottom: calc(var(--space-block) * 1.6 + 1em)"))
        #expect(stil.contains("left: calc(-1 * var(--space-gap) - var(--border-width) + var(--abstand))"))
    }

    @Test func zyklusKaestenBleibenGleichBreit() {
        // The center of the first box is calculated from the number of boxes. A long word must not make a box wider,
        // otherwise return path and arrow lie beside its center: the boxes shrink below their content and break the word.
        let stil = FolienGeruest.folienStil
        #expect(stil.contains(".cycle > li { flex: 1; min-width: 0; overflow-wrap: anywhere; position: relative; }"))
    }

    @Test func zyklusLinieLiegtUnterDerMitteDerKaesten() {
        // The line of the return path is aligned with its center (not its edge) under the first and the last box. The center
        // of a box results from the number of boxes: (width − gaps) / n / 2.
        let stil = FolienGeruest.folienStil
        #expect(stil.contains("--mitte: calc((100% - (var(--n) - 1) * var(--space-gap)) / var(--n) / 2)"))
        #expect(stil.contains("left: calc(var(--mitte) - var(--strich) / 2); right: calc(var(--mitte) - var(--strich) / 2)"))
        #expect(!stil.contains("left: 15%; right: 15%"))
        for n in 3...8 { #expect(stil.contains(".cycle:has(> li:nth-child(\(n))) { --n: \(n); }"), "\(n)") }
    }

    @Test func pfeileZwischenKaestenSitzenMittigInDerLuecke() {
        // `left` and `top` of an absolutely positioned arrow shape refer to the inner edge of the box (behind the border), but the gap
        // starts at its outer edge: without the border as offset the arrow sits shifted when the border is thick.
        let stil = FolienGeruest.folienStil
        #expect(stil.contains("left: calc(-1 * var(--space-gap) - var(--border-width) + var(--abstand)); width: calc(var(--space-gap) - 2 * var(--abstand));"))
        #expect(stil.contains("top: calc(-1 * var(--space-gap) - var(--border-width) + var(--abstand) + var(--shadow-offset)); height: calc(var(--space-gap) - 2 * var(--abstand) - var(--shadow-offset));"))
    }

    @Test func zyklusBrauchtEineGeordneteListe() {
        func stufen(_ html: String) -> [Befund.Stufe] {
            Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2>" + html)).filter { $0.regel == .bausteine }.map(\.stufe)
        }
        #expect(stufen(#"<ul class="cycle"><li>A</li><li>B</li></ul>"#) == [.zuPruefen])
        #expect(stufen(#"<ol class="cycle"><li>A</li><li>B</li></ol>"#).isEmpty)
    }

    @Test func agentKenntDieBausteine() {
        let prompt = AgentKontext.systemPrompt
        for klasse in ["cycle", "pyramid", "matrix", "comparison"] { #expect(prompt.contains(klasse), "\(klasse)") }
    }

    @Test func hervorhebungGiltAuchHier() {
        let html = Bausteine.bereite(#"<ol class="cycle"><li><mark>A</mark></li><li>B</li></ol>"#)
        #expect(html.contains("data-highlight"))
    }
}
