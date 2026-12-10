import Foundation
import Testing
@testable import DevDeckCore

/// Markdown der Speaker Notes beim Tippen: dieselben Regeln wie `NotizenHTML` (fett, kursiv, Code, Listen).
@Suite("Markdown der Notizen")
struct NotizenMarkdownTests {
    private func arten(_ text: String) -> [String] {
        let s = text as NSString
        return NotizenMarkdown.hervorhebungen(in: text).map { "\($0.art):\(s.substring(with: $0.bereich))" }
    }

    @Test func fettUndKursiv() {
        #expect(arten("Ein **wichtiger** Punkt") == ["zeichen:**", "fett:wichtiger", "zeichen:**"])
        #expect(arten("ganz *leise*") == ["zeichen:*", "kursiv:leise", "zeichen:*"])
    }

    @Test func keinCodeInNotizen() {
        // Code gibt es in Notizen nicht: Backticks bleiben gewöhnliche Zeichen.
        #expect(arten("mit `let a`") == [])
        #expect(NotizenHTML.html("mit `let a`") == "<p>mit `let a`</p>")
    }

    @Test func listenzeichenAmZeilenanfang() {
        #expect(arten("- Erster\n- Zweiter") == ["zeichen:- ", "zeichen:- "])
        #expect(arten("1. Eins\n12. Zwölf") == ["zeichen:1. ", "zeichen:12. "])
        #expect(arten("kein - Strich") == [])
    }

    @Test func einzelneSterneOhneGegenstueck() {
        #expect(arten("3 * 4 = 12") == [])
    }

    @Test func gleicheRegelnWieDieDarstellung() {
        // Was hier fett erscheint, wird in Presenter-Ansicht und Export <strong>.
        #expect(NotizenHTML.html("Ein **wichtiger** Punkt").contains("<strong>wichtiger</strong>"))
        #expect(NotizenHTML.html("ganz *leise*").contains("<em>leise</em>"))
    }

    // MARK: Regieanweisungen

    @Test func regieanweisungenInKlammern() {
        #expect(arten("Dann [Pause] und weiter") == ["regie:[Pause]"])
        #expect(arten("[Demo] zeigen, [Klick]") == ["regie:[Demo]", "regie:[Klick]"])
        // Ein Markdown-Link ist keine Regieanweisung, eine offene Klammer auch nicht.
        #expect(arten("[Doku](https://example.com)") == [])
        #expect(arten("nur [ offen") == [])
        #expect(NotizenMarkdown.regieanweisungen(in: "a [Pause] b").map(\.text) == ["[Pause]"])
    }
}

/// Notizen als formatierte Zeilen: Grundlage des Keynote-artigen Notizfelds. Gespeichert wird weiter Markdown.
@Suite("Notizen als Zeilen")
struct NotizenZeilenTests {
    private typealias Z = NotizenMarkdown.Zeile
    private typealias L = NotizenMarkdown.Lauf

    @Test func liestLaeufeUndListen() {
        let zeilen = NotizenMarkdown.zeilen(aus: "Ein **wichtiger** *leiser* `Code` [Pause]\n- Punkt\n  - Unterpunkt\n1. Erster")
        #expect(zeilen[0].liste == nil)
        #expect(zeilen[0].laeufe == [L(text: "Ein "), L(text: "wichtiger", fett: true), L(text: " "), L(text: "leiser", kursiv: true),
                                     L(text: " `Code` [Pause]")])
        #expect(zeilen[1] == Z(liste: .init(ebene: 0, nummeriert: false), laeufe: [L(text: "Punkt")]))
        #expect(zeilen[2].liste == .init(ebene: 1, nummeriert: false))
        #expect(zeilen[3].liste == .init(ebene: 0, nummeriert: true))
    }

    @Test(arguments: [
        "Ein **wichtiger** Punkt",
        "*leise* und `let a = 1`",
        "- Eins\n- Zwei\n  - Unter\n- Drei",
        "1. Eins\n2. Zwei\n  1. Unter\n3. Drei",
        "Absatz\n\nNoch ein Absatz\n- Liste danach",
        "Dann [Pause] und **[Demo]**",
        "",
    ])
    func hinUndZurueckUnveraendert(_ markdown: String) {
        #expect(NotizenMarkdown.markdown(aus: NotizenMarkdown.zeilen(aus: markdown)) == markdown)
    }

    @Test func nummernWerdenNeuGezaehlt() {
        // Wer im Feld Punkte verschiebt, bekommt fortlaufende Nummern.
        #expect(NotizenMarkdown.markdown(aus: NotizenMarkdown.zeilen(aus: "1. A\n1. B\n7. C")) == "1. A\n2. B\n3. C")
    }

    @Test func benachbarteGleicheLaeufeVerschmelzen() {
        let zeile = Z(liste: nil, laeufe: [L(text: "a", fett: true), L(text: "b", fett: true), L(text: "c")])
        #expect(NotizenMarkdown.markdown(aus: [zeile]) == "**ab**c")
    }

    @Test func fettUndKursivZugleich() {
        let zeile = Z(liste: nil, laeufe: [L(text: "beides", fett: true, kursiv: true)])
        #expect(NotizenMarkdown.markdown(aus: [zeile]) == "***beides***")
    }
}
