import Testing
@testable import DevDeckCore

@Suite("Code steps")
struct CodeStepsTests {
    @Test func specificationRead() throws {
        let s = try CodeSteps.read("2 | 3-5 | 7, 9")
        #expect(s == [[2], [3, 4, 5], [7, 9]])
    }

    @Test func whitespaceAreIrrelevant() throws {
        #expect(try CodeSteps.read("1|2-3") == [[1], [2, 3]])
        #expect(try CodeSteps.read("") == [])
    }

    @Test func invalidDetails() {
        #expect(throws: CodeSteps.Failure.self) { try CodeSteps.read("a") }
        #expect(throws: CodeSteps.Failure.self) { try CodeSteps.read("5-3") }
        #expect(throws: CodeSteps.Failure.self) { try CodeSteps.read("0") }
        #expect(throws: CodeSteps.Failure.self) { try CodeSteps.read("2 || 3") }
    }

    @Test func specificationWriteMergesRangesTogether() {
        #expect(CodeSteps.specification([[2], [3, 4, 5], [7, 9], [10, 11, 13]]) == "2 | 3-5 | 7, 9 | 10-11, 13")
    }

    @Test func descriptionForScreenReader() {
        #expect(CodeSteps.description([3]) == "Zeile 3")
        #expect(CodeSteps.description([3, 4, 5]) == "Zeilen 3 bis 5")
        #expect(CodeSteps.description([7, 9]) == "Zeilen 7 und 9")
        #expect(CodeSteps.description([1, 2, 5]) == "Zeilen 1 bis 2 und 5")
    }

    @Test func stepsASlideOverMultipleBlocks() {
        let slide = Slide(id: "s", html: """
        <h2>T</h2>
        <pre><code class="language-swift" data-steps="1 | 2">a
        b</code></pre>
        <pre><code data-steps="3">x
        y
        z</code></pre>
        <pre><code>ohne</code></pre>
        """)
        let steps = CodeSteps.steps(in: slide)
        #expect(steps.count == 3)
        #expect(steps.map(\.block) == [0, 0, 1])
        #expect(steps.map(\.lines) == [[1], [2], [3]])
    }

    @Test func stepErrorForUnknownLinesAndWrongDetails() {
        let slide = Slide(id: "s", html: """
        <h2>T</h2>
        <pre><code data-steps="2 | 12">a
        b</code></pre>
        <pre><code data-steps="x">c</code></pre>
        """)
        let error = CodeSteps.error(in: slide)
        #expect(error.count == 2)
        #expect(error[0].message.contains("12"))
        #expect(error[0].message.contains("2 Zeilen"))
        #expect(error[1].message.contains("„x“"))
        #expect(error.allSatisfy { $0.slideID == "s" })
    }

    @Test func stepErrorAreNoFindings() {
        let slide = Slide(id: "s", html: #"<h2>T</h2><pre><code data-steps="9">a</code></pre>"#)
        #expect(Rules.standard.check(slide).isEmpty)
        #expect(!CodeSteps.error(in: slide).isEmpty)
    }
}

@Suite("Code steps in the scaffold")
struct CodeStepsScaffoldTests {
    private let html = """
    <h2>T</h2>
    <pre><code class="language-swift" data-steps="2 | 1, 3">/* Kommentar
    über zwei Zeilen */
    let x = 1</code></pre>
    """

    private func document(step: Int?) -> String {
        let slide = Slide(id: "s", html: html)
        return SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide]), step: step)
    }

    @Test func withoutStepNothingHighlighted() {
        let d = document(step: nil)
        #expect(!d.contains("line highlighted"))
        #expect(d.contains(#"<span class="line">"#))
    }

    @Test func stepOneHighlightsLineTwoHighlight() {
        let lines = linesFrom(document(step: 1))
        #expect(lines.map(\.highlighted) == [false, true, false])
    }

    @Test func stepTwoHighlightsLinesOneAndThreeHighlight() {
        let lines = linesFrom(document(step: 2))
        #expect(lines.map(\.highlighted) == [true, false, true])
    }

    @Test func linesTextStaysPreservedAndSpansAreBalanced() {
        let lines = linesFrom(document(step: 1))
        #expect(lines.map(\.text) == ["/* Kommentar", "über zwei Zeilen */", "let x = 1"])
        // The comment is closed and reopened on each line.
        #expect(lines[0].html.contains("hljs-comment") && lines[1].html.contains("hljs-comment"))
    }

    @Test func highlightingUsesAccentAndFontWeight() {
        let d = document(step: 1)
        #expect(d.contains(".line.highlighted"))
        #expect(d.contains("var(--color-accent)"))
        #expect(d.contains("font-weight: 700"))
    }

    @Test func consecutiveLinesHaveAContinuousBar() {
        // Lines 3 and 4 highlighted: one bar that ends only at the last line and is rounded only there at the bottom.
        let d = document(step: 1)
        #expect(d.contains(".line.highlighted:has(+ .line.highlighted)::before { bottom: 0; border-bottom-left-radius: 0; border-bottom-right-radius: 0; }"))
        #expect(d.contains(".line.highlighted + .line.highlighted::before { top: 0; border-top-left-radius: 0; border-top-right-radius: 0; }"))
    }

    @Test func barSitsInPaddingWithRadiusOfTheThemes() {
        // The bar lies in the padding of the code block, not at the edge: so a thick border or an accent border does not swallow it.
        let d = document(step: 1)
        #expect(d.contains(".line { display: block; margin: 0 -0.8em; padding: 0 0.8em; min-height: 1.4em; position: relative; }"))
        #expect(d.contains(#".line.highlighted::before { content: ""; position: absolute; left: 0.2em; top: 0.1em; bottom: 0.1em; width: min(calc(var(--line-width) * 2.5), 0.35em); border-radius: min(var(--radius-small), 0.175em); background: var(--color-accent); }"#))
        #expect(d.contains(".line.highlighted { font-weight: 700; }"))
        #expect(!d.contains("inset 6px 0 0"))
    }

    /// Reads the line spans from the rendered document.
    private func linesFrom(_ document: String) -> [(text: String, highlighted: Bool, html: String)] {
        HTMLFragment(document).allElements
            .filter { $0.name == "span" && ($0.attribute("class") ?? "").split(separator: " ").contains("line") }
            .map { e in
                (e.text, (e.attribute("class") ?? "").contains("highlighted"),
                 e.allDescendants.map { $0.attribute("class") ?? "" }.joined(separator: " "))
            }
    }
}
