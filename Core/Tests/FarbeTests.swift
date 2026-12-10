import Testing
@testable import DevDeckCore

@Suite("Colors and contrast")
struct ColorTests {
    @Test func hexInAllForms() {
        #expect(Color(css: "#fff") == Color(red: 255, green: 255, blue: 255))
        #expect(Color(css: "#1A2b3C") == Color(red: 0x1a, green: 0x2b, blue: 0x3c))
        #expect(Color(css: "  #000000 ") == Color(red: 0, green: 0, blue: 0))
    }

    @Test func rgbNotation() {
        #expect(Color(css: "rgb(10, 20, 30)") == Color(red: 10, green: 20, blue: 30))
        #expect(Color(css: "rgb(10 20 30)") == Color(red: 10, green: 20, blue: 30))
    }

    @Test func invalidValues() {
        #expect(Color(css: "red") == nil)
        #expect(Color(css: "#12") == nil)
        #expect(Color(css: "#ggg") == nil)
        #expect(Color(css: "rgb(300, 0, 0)") == nil)
        #expect(Color(css: "") == nil)
    }

    @Test func hexOutput() {
        #expect(Color(red: 26, green: 43, blue: 60).hex == "#1a2b3c")
    }

    @Test func contrastBlackWhiteIs21() {
        let k = Color(css: "#000")!.contrast(to: Color(css: "#fff")!)
        #expect(abs(k - 21) < 0.01)
    }

    @Test func contrastIsSymmetric() {
        let a = Color(css: "#336699")!, b = Color(css: "#f0f0f0")!
        #expect(abs(a.contrast(to: b) - b.contrast(to: a)) < 0.0001)
    }

    @Test func knownLimits() {
        // #767676 on white is the well-known borderline case just above 4.5 : 1, #777777 just below.
        let white = Color(css: "#fff")!
        #expect(Color(css: "#767676")!.contrast(to: white) >= 4.5)
        #expect(Color(css: "#777777")!.contrast(to: white) < 4.5)
    }
}
