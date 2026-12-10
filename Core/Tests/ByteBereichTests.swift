import Testing
@testable import DevDeckCore

/// WebKit loads videos in pieces; the app's media scheme answers `Range` requests (ADR 0014).
@Suite("Byte ranges")
struct ByteRangeTests {
    @Test func ofTo() {
        #expect(ByteRange.read("bytes=0-1", total: 100) == 0..<2)
        #expect(ByteRange.read("bytes=10-99", total: 100) == 10..<100)
    }

    @Test func openEnd() {
        #expect(ByteRange.read("bytes=90-", total: 100) == 90..<100)
    }

    @Test func endBeyondTheFileIsTruncated() {
        #expect(ByteRange.read("bytes=50-1000", total: 100) == 50..<100)
    }

    @Test func lastBytes() {
        #expect(ByteRange.read("bytes=-10", total: 100) == 90..<100)
        #expect(ByteRange.read("bytes=-500", total: 100) == 0..<100)
    }

    @Test func invalid() {
        #expect(ByteRange.read("bytes=100-", total: 100) == nil)
        #expect(ByteRange.read("bytes=5-2", total: 100) == nil)
        #expect(ByteRange.read("items=0-1", total: 100) == nil)
        #expect(ByteRange.read("bytes=0-1, 5-6", total: 100) == nil)
        #expect(ByteRange.read("bytes=0-1", total: 0) == nil)
    }

    @Test func headerTheResponse() {
        #expect(ByteRange.contentRange(10..<20, total: 100) == "bytes 10-19/100")
    }

    @Test func mimeTypeForSubtitle() {
        #expect(ByteRange.mimeType(for: "demo.vtt") == "text/vtt")
        #expect(ByteRange.mimeType(for: "demo.mp4") == "video/mp4")
        #expect(ByteRange.mimeType(for: "demo.mov") == "video/quicktime")
        #expect(ByteRange.mimeType(for: "logo.png") == "image/png")
    }

    @Test func stillImageName() {
        #expect(Deck.stillImageName(forVideo: "demo.mp4") == "demo-standbild.jpg")
    }
}
