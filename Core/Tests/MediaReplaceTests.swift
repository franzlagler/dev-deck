import Foundation
import Testing
@testable import DevDeckCore

@Suite("Fingerprint of a medium")
struct MediaMetricTests {
    @Test func sameContentSameMetric() {
        #expect(Data([1, 2, 3]).metric == Data([1, 2, 3]).metric)
    }

    @Test func sameSizeOtherContentOtherMetric() {
        #expect(Data([1, 2, 3]).metric != Data([1, 2, 4]).metric)
        let upper = Data(repeating: 7, count: 100_000)
        var changed = upper
        changed[10] = 8
        var atEnd = upper
        atEnd[99_990] = 8
        #expect(upper.metric != changed.metric)
        #expect(upper.metric != atEnd.metric)
    }
}

@Suite("Replacing a medium")
struct MediaReplaceTests {
    private func deck() -> Deck {
        var deck = Deck(language: "de", slides: [Slide(id: "s", html: #"<h2>T</h2><img src="media/logo.png" alt="Logo">"#)])
        deck.addMediumAdd(fileName: "logo.png", data: Data([1, 2, 3]))
        deck.setTextAlternative(TextAlternative(text: "The logo"), forMedium: "logo.png")
        return deck
    }

    @Test func contentIsReplacedNameAndTextAlternativeRemain() throws {
        var deck = deck()
        try deck.replaceMedium("logo.png", through: Data([9, 9]), fileName: "new-logo.png")
        #expect(deck.media["logo.png"] == Data([9, 9]))
        #expect(deck.media.count == 1)
        #expect(deck.textAlternative(ofMedium: "logo.png").text == "The logo")
        #expect(ReferenceCheck.check(deck).isEmpty)
    }

    @Test func sameSizeIsAnywayReplaces() throws {
        var deck = deck()
        try deck.replaceMedium("logo.png", through: Data([7, 7, 7]), fileName: "logo.png")
        #expect(deck.media["logo.png"] == Data([7, 7, 7]))
    }

    @Test func unknownMediumIsRejected() {
        var deck = deck()
        #expect(throws: MediaError.mediumMissing("nope.png")) {
            try deck.replaceMedium("nope.png", through: Data([1]), fileName: "nope.png")
        }
    }

    @Test func otherMediaTypeIsRejected() {
        var deck = deck()
        #expect(throws: MediaError.otherKind) {
            try deck.replaceMedium("logo.png", through: Data([1]), fileName: "movie.mp4")
        }
        #expect(deck.media["logo.png"] == Data([1, 2, 3]))
    }

    @Test func fileNameWithUnknownEndingIsRejected() {
        var deck = deck()
        #expect(throws: MediaError.otherKind) {
            try deck.replaceMedium("logo.png", through: Data([1]), fileName: "note.txt")
        }
    }

    @Test func otherImageExtensionIsRejected() {
        // The name stays, so the format must stay too: an SVG under “logo.png” would no longer be displayed.
        var deck = deck()
        #expect(throws: MediaError.otherKind) {
            try deck.replaceMedium("logo.png", through: Data([5]), fileName: "photo.svg")
        }
    }

    @Test func jpgAndJpegCountAsEqual() throws {
        var deck = Deck(language: "de", slides: [])
        deck.addMediumAdd(fileName: "photo.jpg", data: Data([1]))
        try deck.replaceMedium("photo.jpg", through: Data([2]), fileName: "Anderes Foto.JPEG")
        #expect(deck.media["photo.jpg"] == Data([2]))
    }

    @Test func endingUpperAndLowercaseIrrelevant() throws {
        var deck = deck()
        try deck.replaceMedium("logo.png", through: Data([5]), fileName: "NEW.PNG")
        #expect(deck.media["logo.png"] == Data([5]))
    }
}
