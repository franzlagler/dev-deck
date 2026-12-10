import Foundation
import Testing
@testable import DevDeckCore

/// Cycle, matrix, pyramid and comparison: Building blocks made of lists and tables (ADR 0041).
@Suite("New building blocks")
struct NewBuildingBlocksTests {
    private let de = Deck(language: "de", slides: [])
    private let en = Deck(language: "en", slides: [])
    private let new: [SlidesElement] = [.cycle, .matrix, .pyramid, .comparison]

    @Test func inTheGalleryBelowBuildingBlocks() {
        #expect(new.map(\.name) == ["Cycle", "Matrix", "Pyramid", "Comparison"])
        for element in new { #expect(element.group == "Building blocks", "\(element.name)") }
        #expect(SlidesElement.allCases.filter { $0.group == "Building blocks" }.count == 9)
        #expect(new.allSatisfy { !$0.needsDialog })
    }

    @Test func cycleIsAOrderedList() {
        let html = SlidesElement.cycle.html(in: de)!
        let list = HTMLFragment(html).root.children("ol").first
        #expect(list?.attribute("class") == "cycle")
        #expect(list?.children("li").count == 3)
    }

    @Test func pyramidIsAOrderedListOfUpByBottom() {
        let list = HTMLFragment(SlidesElement.pyramid.html(in: de)!).root.children("ol").first
        #expect(list?.attribute("class") == "pyramid")
        #expect(list?.children("li").count == 3)
    }

    @Test func matrixIsATableWithAxisHeaders() {
        let table = HTMLFragment(SlidesElement.matrix.html(in: de)!).root.children("table").first
        #expect(table?.attribute("class") == "matrix")
        #expect(table?.children("caption").count == 1)
        #expect(table?.descendants("th").filter { $0.attribute("scope") == "col" }.count == 2)
        #expect(table?.descendants("th").filter { $0.attribute("scope") == "row" }.count == 2)
        #expect(table?.descendants("td").filter { !$0.normalizedText.isEmpty }.count == 4)
    }

    @Test func comparisonIsATableWithHeaders() {
        let table = HTMLFragment(SlidesElement.comparison.html(in: de)!).root.children("table").first
        #expect(table?.attribute("class") == "comparison")
        #expect(table?.children("caption").count == 1)
        #expect(table?.descendants("th").filter { $0.attribute("scope") == "col" }.count == 2)
        #expect(table?.descendants("th").filter { $0.attribute("scope") == "row" }.count == 2)
    }

    @Test(arguments: [SlidesElement.cycle, .matrix, .pyramid, .comparison])
    func withoutFindingsInBothLanguages(_ element: SlidesElement) {
        for deck in [de, en] {
            let slide = Slide(id: "s", html: "<h2>T</h2>\n" + element.html(in: deck)!)
            #expect(Rules.standard.check(slide).isEmpty, "\(element.name) \(deck.language)")
        }
    }

    @Test func englishPlaceholder() {
        #expect(SlidesElement.matrix.html(in: en)!.contains("Low effort"))
        #expect(SlidesElement.comparison.html(in: en)!.contains("Option A"))
        #expect(SlidesElement.pyramid.html(in: en)!.contains("Base"))
    }

    @Test func searchTerms() {
        #expect(SlidesElement.search("cycle").contains(.cycle))
        #expect(SlidesElement.search("2x2").contains(.matrix))
        #expect(SlidesElement.search("pyramid").contains(.pyramid))
        #expect(SlidesElement.search("comparison").contains(.comparison))
    }

    @Test func classesInCatalog() {
        let names = Classes.catalog.map(\.name)
        for className in ["cycle", "pyramid", "matrix", "comparison"] {
            #expect(names.contains(className), "\(className)")
            #expect(Classes.catalog.first { $0.name == className }?.group == "Building blocks")
        }
    }

    @Test func stylesheetKnowsTheBuildingBlocks() {
        let style = SlidesScaffold.slidesStyle
        for pattern in [".cycle", ".pyramid", ".matrix", ".comparison", ".cycle::after", ":nth-last-child(2)"] {
            #expect(style.contains(pattern), "\(pattern)")
        }
        // As boxes in the Theme: background and border apply to them too.
        #expect(Classes.boxListenSelector.contains(".cycle"))
        #expect(Classes.boxListenSelector.contains(".pyramid"))
        // Their lists do not draw bullets of their own.
        #expect(style.contains(".pyramid, .agenda") || style.contains(".cycle, .pyramid"))
    }

    @Test func allArrowsAreSameDrawnBlockArrow() {
        // One arrow for everything: traced after the bold system arrow (shaft 0.119 em, tip 0.62 em wide), as a shape with clip-path.
        // Flow horizontal and vertical, the arrows in the cycle and its return path share stroke width (--stroke) and tip (--half).
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains("--stroke: 0.12em") && style.contains("--half: 0.31em"))
        #expect(!style.contains("--kopf") && !style.contains("--flanke") && !style.contains("--breite"))
        // Horizontal (flow and cycle), vertical (flow) and upward (return path): one polygon each made of shaft and open tip.
        let v = "calc(var(--stroke) * 1.4142)"
        #expect(style.contains("clip-path: polygon(0 calc(var(--half) - var(--stroke) / 2), calc(100% - \(v) - var(--stroke) / 2) calc(var(--half) - var(--stroke) / 2), calc(100% - \(v) - var(--half)) 0, calc(100% - var(--half)) 0, 100% var(--half), calc(100% - var(--half)) calc(2 * var(--half)), calc(100% - \(v) - var(--half)) calc(2 * var(--half)), calc(100% - \(v) - var(--stroke) / 2) calc(var(--half) + var(--stroke) / 2), 0 calc(var(--half) + var(--stroke) / 2));"))
        #expect(style.contains("clip-path: polygon(calc(var(--half) - var(--stroke) / 2) 0, calc(var(--half) - var(--stroke) / 2) calc(100% - \(v) - var(--stroke) / 2), 0 calc(100% - \(v) - var(--half)), 0 calc(100% - var(--half)), var(--half) 100%, calc(2 * var(--half)) calc(100% - var(--half)), calc(2 * var(--half)) calc(100% - \(v) - var(--half)), calc(var(--half) + var(--stroke) / 2) calc(100% - \(v) - var(--stroke) / 2), calc(var(--half) + var(--stroke) / 2) 0);"))
        #expect(style.contains("clip-path: polygon(calc(var(--half) - var(--stroke) / 2) 100%, calc(var(--half) - var(--stroke) / 2) calc(\(v) + var(--stroke) / 2), 0 calc(\(v) + var(--half)), 0 var(--half), var(--half) 0, calc(2 * var(--half)) var(--half), calc(2 * var(--half)) calc(\(v) + var(--half)), calc(var(--half) + var(--stroke) / 2) calc(\(v) + var(--stroke) / 2), calc(var(--half) + var(--stroke) / 2) 100%);"))
        #expect(!style.contains("content: \"▲\""))
    }

    @Test func cycleReturnPathLiesWithShaftOnTheLine() {
        // The shaft of the return-path arrow and the line have the same center (--middle) and width (--stroke): they cannot drift
        // apart. The line is an inner shadow, not a border: WebKit rounds borders to whole pixels.
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains("left: calc(var(--middle) - var(--half)); width: calc(2 * var(--half));"))
        #expect(style.contains("box-shadow: inset 0 0 0 var(--stroke) var(--color-border)"))
        #expect(style.contains("clip-path: inset(var(--stroke) 0 0 0)"))
        // Space below the boxes; the arrows between the boxes stay centered in the box, with the border as offset.
        #expect(style.contains("padding-bottom: calc(var(--space-block) * 1.6 + 1em)"))
        #expect(style.contains("left: calc(-1 * var(--space-gap) - var(--border-width) + var(--inset))"))
    }

    @Test func cycleBoxesRemainEqualWide() {
        // The center of the first box is calculated from the number of boxes. A long word must not make a box wider,
        // otherwise return path and arrow lie beside its center: the boxes shrink below their content and break the word.
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains(".cycle > li { flex: 1; min-width: 0; overflow-wrap: anywhere; position: relative; }"))
    }

    @Test func cycleLineLiesBelowTheCenterTheBoxes() {
        // The line of the return path is aligned with its center (not its edge) under the first and the last box. The center
        // of a box results from the number of boxes: (width − gaps) / n / 2.
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains("--middle: calc((100% - (var(--n) - 1) * var(--space-gap)) / var(--n) / 2)"))
        #expect(style.contains("left: calc(var(--middle) - var(--stroke) / 2); right: calc(var(--middle) - var(--stroke) / 2)"))
        #expect(!style.contains("left: 15%; right: 15%"))
        for n in 3...8 { #expect(style.contains(".cycle:has(> li:nth-child(\(n))) { --n: \(n); }"), "\(n)") }
    }

    @Test func arrowsBetweenBoxesSitCenteredInTheGap() {
        // `left` and `top` of an absolutely positioned arrow shape refer to the inner edge of the box (behind the border), but the gap
        // starts at its outer edge: without the border as offset the arrow sits shifted when the border is thick.
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains("left: calc(-1 * var(--space-gap) - var(--border-width) + var(--inset)); width: calc(var(--space-gap) - 2 * var(--inset));"))
        #expect(style.contains("top: calc(-1 * var(--space-gap) - var(--border-width) + var(--inset) + var(--shadow-offset)); height: calc(var(--space-gap) - 2 * var(--inset) - var(--shadow-offset));"))
    }

    @Test func cycleNeedsAOrderedList() {
        func steps(_ html: String) -> [Finding.Step] {
            Rules.standard.check(Slide(id: "s", html: "<h2>T</h2>" + html)).filter { $0.rule == .buildingBlocks }.map(\.step)
        }
        #expect(steps(#"<ul class="cycle"><li>A</li><li>B</li></ul>"#) == [.toCheck])
        #expect(steps(#"<ol class="cycle"><li>A</li><li>B</li></ol>"#).isEmpty)
    }

    @Test func agentKnowsTheBuildingBlocks() {
        let prompt = AgentContext.systemPrompt
        for className in ["cycle", "pyramid", "matrix", "comparison"] { #expect(prompt.contains(className), "\(className)") }
    }

    @Test func highlightingAppliesAlsoHere() {
        let html = BuildingBlocks.prepare(#"<ol class="cycle"><li><mark>A</mark></li><li>B</li></ol>"#)
        #expect(html.contains("data-highlight"))
    }
}
