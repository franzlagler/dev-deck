import Testing
@testable import DevDeckCore

@Suite("Colors and contrast")
struct FarbeTests {
    @Test func hexInAllenFormen() {
        #expect(Farbe(css: "#fff") == Farbe(rot: 255, gruen: 255, blau: 255))
        #expect(Farbe(css: "#1A2b3C") == Farbe(rot: 0x1a, gruen: 0x2b, blau: 0x3c))
        #expect(Farbe(css: "  #000000 ") == Farbe(rot: 0, gruen: 0, blau: 0))
    }

    @Test func rgbSchreibweise() {
        #expect(Farbe(css: "rgb(10, 20, 30)") == Farbe(rot: 10, gruen: 20, blau: 30))
        #expect(Farbe(css: "rgb(10 20 30)") == Farbe(rot: 10, gruen: 20, blau: 30))
    }

    @Test func ungueltigeWerte() {
        #expect(Farbe(css: "red") == nil)
        #expect(Farbe(css: "#12") == nil)
        #expect(Farbe(css: "#ggg") == nil)
        #expect(Farbe(css: "rgb(300, 0, 0)") == nil)
        #expect(Farbe(css: "") == nil)
    }

    @Test func hexAusgabe() {
        #expect(Farbe(rot: 26, gruen: 43, blau: 60).hex == "#1a2b3c")
    }

    @Test func kontrastSchwarzWeissIst21() {
        let k = Farbe(css: "#000")!.kontrast(zu: Farbe(css: "#fff")!)
        #expect(abs(k - 21) < 0.01)
    }

    @Test func kontrastIstSymmetrisch() {
        let a = Farbe(css: "#336699")!, b = Farbe(css: "#f0f0f0")!
        #expect(abs(a.kontrast(zu: b) - b.kontrast(zu: a)) < 0.0001)
    }

    @Test func bekannteGrenzwerte() {
        // #767676 on white is the well-known borderline case just above 4.5 : 1, #777777 just below.
        let weiss = Farbe(css: "#fff")!
        #expect(Farbe(css: "#767676")!.kontrast(zu: weiss) >= 4.5)
        #expect(Farbe(css: "#777777")!.kontrast(zu: weiss) < 4.5)
    }
}
