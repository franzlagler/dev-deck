import Testing
@testable import DevDeckCore

@Suite("Colors and contrast")
struct ColorTests {
    @Test func hexInAllForms() {
        #expect(RGBColor(css: "#fff") == RGBColor(red: 255, green: 255, blue: 255))
        #expect(RGBColor(css: "#1A2b3C") == RGBColor(red: 0x1a, green: 0x2b, blue: 0x3c))
        #expect(RGBColor(css: "  #000000 ") == RGBColor(red: 0, green: 0, blue: 0))
    }

    @Test func rgbNotation() {
        #expect(RGBColor(css: "rgb(10, 20, 30)") == RGBColor(red: 10, green: 20, blue: 30))
        #expect(RGBColor(css: "rgb(10 20 30)") == RGBColor(red: 10, green: 20, blue: 30))
    }

    @Test func invalidValues() {
        #expect(RGBColor(css: "red") == nil)
        #expect(RGBColor(css: "#12") == nil)
        #expect(RGBColor(css: "#ggg") == nil)
        #expect(RGBColor(css: "rgb(300, 0, 0)") == nil)
        #expect(RGBColor(css: "") == nil)
    }

    @Test func hexOutput() {
        #expect(RGBColor(red: 26, green: 43, blue: 60).hex == "#1a2b3c")
    }

    @Test func contrastBlackWhiteIs21() {
        let k = RGBColor(css: "#000")!.contrast(to: RGBColor(css: "#fff")!)
        #expect(abs(k - 21) < 0.01)
    }

    @Test func contrastIsSymmetric() {
        let a = RGBColor(css: "#336699")!, b = RGBColor(css: "#f0f0f0")!
        #expect(abs(a.contrast(to: b) - b.contrast(to: a)) < 0.0001)
    }

    @Test func knownLimits() {
        // #767676 on white is the well-known borderline case just above 4.5 : 1, #777777 just below.
        let white = RGBColor(css: "#fff")!
        #expect(RGBColor(css: "#767676")!.contrast(to: white) >= 4.5)
        #expect(RGBColor(css: "#777777")!.contrast(to: white) < 4.5)
    }
}
