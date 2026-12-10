import Foundation
import Testing
@testable import DevDeckCore

/// Pixel values in the Theme editor: you only change the number, „px“ is fixed behind it. What is still saved is „12px“.
@Suite("PixelValues")
struct PixelValuesTests {
    @Test func whichTokensInPixelsAre() {
        for name in ["size-base", "space-slide", "space-block", "space-gap", "radius", "radius-small", "border-width", "line-width"] {
            #expect(TokenSchema.token(name)?.inPixels == true, "\(name)")
        }
        for name in ["color-text", "font-body", "line-height-text", "letter-spacing-heading", "size-scale", "size-code"] {
            #expect(TokenSchema.token(name)?.inPixels == false, "\(name)")
        }
    }

    @Test func numberWithoutUnit() {
        #expect(TokenDefinition.pixelCount("12px") == "12")
        #expect(TokenDefinition.pixelCount("1.5px") == "1.5")
        #expect(TokenDefinition.pixelCount("0px") == "0")
        #expect(TokenDefinition.pixelCount(" 40px ") == "40")
    }

    @Test func inputIsToThePixelValue() {
        #expect(TokenDefinition.pixelValue(fromInput: "12") == "12px")
        #expect(TokenDefinition.pixelValue(fromInput: "0") == "0px")
        // Comma as in German, a pasted „px“ and whitespace do no harm.
        #expect(TokenDefinition.pixelValue(fromInput: "1,5") == "1.5px")
        #expect(TokenDefinition.pixelValue(fromInput: " 24px ") == "24px")
        #expect(TokenDefinition.pixelValue(fromInput: "2.5.1") == "2.51px")
        // Without a digit it stays empty – the editor then shows the message, the default value applies.
        #expect(TokenDefinition.pixelValue(fromInput: "") == "")
        #expect(TokenDefinition.pixelValue(fromInput: "abc") == "")
    }
}

/// Borders and lines separately: borders may disappear, lines of the hierarchy never (WCAG 1.4.11).
@Suite("Rahmen- und Linienstärke")
struct FrameAndLinesTests {
    @Test func borderWidthOfNullToTen() throws {
        let token = try #require(TokenSchema.token("border-width"))
        #expect(token.titleText == "Rahmenstärke")
        for value in ["0px", "1px", "2.5px", "10px"] { #expect(token.check(value) == nil, "\(value)") }
        for value in ["11px", "-1px"] { #expect(token.check(value) != nil, "\(value)") }
    }

    @Test func lineWidthOfOneToTen() throws {
        let token = try #require(TokenSchema.token("line-width"))
        #expect(token.titleText == "Linienstärke")
        #expect(token.group == .boxes)
        #expect(token.inheritsOf == "border-width")
        for value in ["1px", "10px"] { #expect(token.check(value) == nil, "\(value)") }
        for value in ["0px", "0.5px", "11px"] { #expect(token.check(value) != nil, "\(value)") }
        let names = TokenGroup.boxes.tokens.map(\.name)
        #expect(names.firstIndex(of: "line-width") == names.firstIndex(of: "border-width")! + 1)
    }

    @Test func lineInheritsTheBorderWidthNeverBelowAPixel() {
        // Existing Themes look the same; without a border the line stays visible.
        #expect(Theme(name: "T", values: ["border-width": "2px"]).value("line-width") == "2px")
        #expect(Theme(name: "T", values: ["border-width": "0px"]).value("line-width") == "1px")
        #expect(Theme(name: "T", values: ["border-width": "0px", "line-width": "4px"]).value("line-width") == "4px")
        #expect(Theme.standard.value("line-width") == Theme.standard.value("border-width"))
    }

    @Test func hierarchyDrawsWithTheLineWidth() {
        let style = SlidesScaffold.slidesStyle
        // The return path of the cycle has the stroke width of the arrows (--strich), not the line weight of the Theme: it belongs to the arrows.
        let lines = style.split(separator: "\n").filter { $0.contains("solid var(--color-border)") && !$0.contains("--strich") }
        #expect(lines.count >= 4)
        for line in lines { #expect(line.contains("var(--line-width) solid"), "\(line)") }
        #expect(style.contains("border: var(--border-width) solid var(--color-box-border)"))
    }
}
