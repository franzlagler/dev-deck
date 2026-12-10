import Testing
@testable import DevDeckCore

/// WebKit lädt Videos stückweise; das Medien-Schema der App beantwortet `Range`-Anfragen (ADR 0014).
@Suite("Byte-Bereiche")
struct ByteBereichTests {
    @Test func vonBis() {
        #expect(ByteBereich.lies("bytes=0-1", gesamt: 100) == 0..<2)
        #expect(ByteBereich.lies("bytes=10-99", gesamt: 100) == 10..<100)
    }

    @Test func offenesEnde() {
        #expect(ByteBereich.lies("bytes=90-", gesamt: 100) == 90..<100)
    }

    @Test func endeJenseitsDerDateiWirdGekappt() {
        #expect(ByteBereich.lies("bytes=50-1000", gesamt: 100) == 50..<100)
    }

    @Test func letzteBytes() {
        #expect(ByteBereich.lies("bytes=-10", gesamt: 100) == 90..<100)
        #expect(ByteBereich.lies("bytes=-500", gesamt: 100) == 0..<100)
    }

    @Test func ungueltig() {
        #expect(ByteBereich.lies("bytes=100-", gesamt: 100) == nil)
        #expect(ByteBereich.lies("bytes=5-2", gesamt: 100) == nil)
        #expect(ByteBereich.lies("items=0-1", gesamt: 100) == nil)
        #expect(ByteBereich.lies("bytes=0-1, 5-6", gesamt: 100) == nil)
        #expect(ByteBereich.lies("bytes=0-1", gesamt: 0) == nil)
    }

    @Test func kopfDerAntwort() {
        #expect(ByteBereich.contentRange(10..<20, gesamt: 100) == "bytes 10-19/100")
    }

    @Test func mimeTypFuerUntertitel() {
        #expect(ByteBereich.mimeTyp(fuer: "demo.vtt") == "text/vtt")
        #expect(ByteBereich.mimeTyp(fuer: "demo.mp4") == "video/mp4")
        #expect(ByteBereich.mimeTyp(fuer: "demo.mov") == "video/quicktime")
        #expect(ByteBereich.mimeTyp(fuer: "logo.png") == "image/png")
    }

    @Test func standbildName() {
        #expect(Deck.standbildName(fuerVideo: "demo.mp4") == "demo-standbild.jpg")
    }
}
