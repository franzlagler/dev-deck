import Foundation
import Testing
@testable import DevDeckCore

/// Markdown of the speaker notes while typing: the same rules as `NotizenHTML` (bold, italic, code, lists).
@Suite("Markdown der Notizen")
struct NotesMarkdownTests {
    private func kinds(_ text: String) -> [String] {
        let s = text as NSString
        return NotesMarkdown.highlights(in: text).map { "\($0.kind):\(s.substring(with: $0.range))" }
    }

    @Test func boldAndItalic() {
        #expect(kinds("Ein **wichtiger** Punkt") == ["character:**", "bold:wichtiger", "character:**"])
        #expect(kinds("ganz *leise*") == ["character:*", "italic:leise", "character:*"])
    }

    @Test func noCodeInNotes() {
        // There is no code in notes: backticks remain ordinary characters.
        #expect(kinds("mit `let a`") == [])
        #expect(NotesHTML.html("mit `let a`") == "<p>mit `let a`</p>")
    }

    @Test func listMarkerAtLineStart() {
        #expect(kinds("- Erster\n- Zweiter") == ["character:- ", "character:- "])
        #expect(kinds("1. Eins\n12. Zwölf") == ["character:1. ", "character:12. "])
        #expect(kinds("kein - Strich") == [])
    }

    @Test func singleStarsWithoutCounterpart() {
        #expect(kinds("3 * 4 = 12") == [])
    }

    @Test func sameRulesLikeTheDisplay() {
        // What appears bold here becomes <strong> in presenter view and export.
        #expect(NotesHTML.html("Ein **wichtiger** Punkt").contains("<strong>wichtiger</strong>"))
        #expect(NotesHTML.html("ganz *leise*").contains("<em>leise</em>"))
    }

    // MARK: Regieanweisungen

    @Test func stageDirectionsInParentheses() {
        #expect(kinds("Dann [Pause] und weiter") == ["direction:[Pause]"])
        #expect(kinds("[Demo] zeigen, [Klick]") == ["direction:[Demo]", "direction:[Klick]"])
        // A Markdown link is not a stage direction, and neither is an open bracket.
        #expect(kinds("[Doku](https://example.com)") == [])
        #expect(kinds("nur [ offen") == [])
        #expect(NotesMarkdown.stageDirections(in: "a [Pause] b").map(\.text) == ["[Pause]"])
    }
}

/// Notes as formatted lines: basis of the Keynote-like notes field. Markdown is still what gets saved.
@Suite("Notizen als Zeilen")
struct NotesLinesTests {
    private typealias Z = NotesMarkdown.Line
    private typealias L = NotesMarkdown.Run

    @Test func readsRunsAndListen() {
        let lines = NotesMarkdown.lines(from: "Ein **wichtiger** *leiser* `Code` [Pause]\n- Punkt\n  - Unterpunkt\n1. Erster")
        #expect(lines[0].list == nil)
        #expect(lines[0].runs == [L(text: "Ein "), L(text: "wichtiger", bold: true), L(text: " "), L(text: "leiser", italic: true),
                                     L(text: " `Code` [Pause]")])
        #expect(lines[1] == Z(list: .init(layer: 0, numbered: false), runs: [L(text: "Punkt")]))
        #expect(lines[2].list == .init(layer: 1, numbered: false))
        #expect(lines[3].list == .init(layer: 0, numbered: true))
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
    func forthAndBackUnchanged(_ markdown: String) {
        #expect(NotesMarkdown.markdown(from: NotesMarkdown.lines(from: markdown)) == markdown)
    }

    @Test func numbersAreNewCounted() {
        // Whoever moves items in the field gets consecutive numbers.
        #expect(NotesMarkdown.markdown(from: NotesMarkdown.lines(from: "1. A\n1. B\n7. C")) == "1. A\n2. B\n3. C")
    }

    @Test func adjacentSameRunsMerge() {
        let line = Z(list: nil, runs: [L(text: "a", bold: true), L(text: "b", bold: true), L(text: "c")])
        #expect(NotesMarkdown.markdown(from: [line]) == "**ab**c")
    }

    @Test func boldAndItalicSimultaneously() {
        let line = Z(list: nil, runs: [L(text: "both", bold: true, italic: true)])
        #expect(NotesMarkdown.markdown(from: [line]) == "***both***")
    }
}
