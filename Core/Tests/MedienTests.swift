import Foundation
import Testing
@testable import DevDeckCore

@Suite("Medien")
struct MediaTests {
    private let png = Data([0x89, 0x50, 0x4E, 0x47])

    @Test func mediumAddReturnsReference() {
        var deck = Deck(language: "de", slides: [])
        let name = deck.addMediumAdd(fileName: "Architecture.png", data: png)
        #expect(name == "architecture.png")
        #expect(deck.media[name] == png)
        #expect(Deck.reference(onMedium: name) == "media/architecture.png")
    }

    @Test func fileNamesAreUnified() {
        var deck = Deck(language: "de", slides: [])
        #expect(deck.addMediumAdd(fileName: "My Image (final).PNG", data: png) == "my-image-final.png")
        #expect(deck.addMediumAdd(fileName: "Übersicht.svg", data: png) == "uebersicht.svg")
    }

    @Test func sameNameGetsCounter() {
        var deck = Deck(language: "de", slides: [])
        let a = deck.addMediumAdd(fileName: "logo.png", data: png)
        let b = deck.addMediumAdd(fileName: "logo.png", data: Data([1]))
        #expect(a == "logo.png")
        #expect(b == "logo-2.png")
        #expect(deck.media.count == 2)
    }

    @Test func mediumDelete() {
        var deck = Deck(language: "de", slides: [])
        let name = deck.addMediumAdd(fileName: "a.png", data: png)
        deck.deleteMedium(name)
        #expect(deck.media.isEmpty)
    }

    @Test func mediaAreInPackageStored() throws {
        var deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        deck.addMediumAdd(fileName: "a.png", data: png)
        let package = try deck.package()
        #expect(package.fileWrappers?["media"]?.fileWrappers?["a.png"]?.regularFileContents == png)
        #expect(try Deck(package: package) == deck)
    }

    @Test func packageWithoutMediaFolderIsValid() throws {
        let deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        #expect(try Deck(package: deck.package()).media.isEmpty)
    }

    @Test func usagesAMedium() {
        var deck = Deck(language: "de", slides: [
            Slide(id: "a", html: #"<img src="media/logo.png" alt="Logo">"#),
            Slide(id: "b", html: "<p>without image</p>"),
            Slide(id: "c", html: #"<img src="media/logo.png" alt="Logo"><img src="media/logo.png" alt="">"#),
        ])
        let name = deck.addMediumAdd(fileName: "logo.png", data: png)
        #expect(deck.usages(ofMedium: name) == ["a", "c"])
        #expect(deck.usages(ofMedium: "unbenutzt.png").isEmpty)
    }

    @Test func onlyImageFormatsAreAllowed() {
        #expect(Deck.isSupportedMedium("foto.JPG"))
        #expect(Deck.isSupportedMedium("grafik.svg"))
        #expect(!Deck.isSupportedMedium("skript.js"))
        #expect(!Deck.isSupportedMedium("without-ending"))
    }
}

@Suite("ReferenceErrors")
struct ReferenceErrorsTests {
    private func deck(_ html: String, media: [String] = []) -> Deck {
        var d = Deck(language: "de", slides: [Slide(id: "s", html: html)])
        for name in media { d.addMediumAdd(fileName: name, data: Data([0])) }
        return d
    }

    @Test func existingMediumIsOk() {
        #expect(ReferenceCheck.check(deck(#"<img src="media/a.png" alt="A">"#, media: ["a.png"])).isEmpty)
    }

    @Test func missingMediumIsReferenceErrors() {
        let error = ReferenceCheck.check(deck(#"<img src="media/missing.png" alt="A">"#))
        #expect(error == [ReferenceErrors(slideID: "s", reference: "media/missing.png")])
    }

    @Test func relativeReferenceOutsideTheMediaIsReferenceErrors() {
        #expect(ReferenceCheck.check(deck(#"<img src="architecture.png" alt="A">"#)).count == 1)
        #expect(ReferenceCheck.check(deck(#"<img src="../secret.png" alt="A">"#)).count == 1)
    }

    @Test func externalAndEmbeddedSourcesAreNotChecked() {
        #expect(ReferenceCheck.check(deck(#"<img src="https://example.com/a.png" alt="A">"#)).isEmpty)
        #expect(ReferenceCheck.check(deck(#"<img src="data:image/png;base64,AAAA" alt="A">"#)).isEmpty)
    }

    @Test func percentEncodedReferencesAreResolved() {
        var d = Deck(language: "de", slides: [])
        d.media["a b.png"] = Data([0]) // e.g. placed into the package from outside
        d.slides = [Slide(id: "s", html: #"<img src="media/a%20b.png" alt="A">"#)]
        #expect(ReferenceCheck.check(d).isEmpty)
    }

    @Test func referenceErrorsAreNoFindings() {
        let d = deck(#"<h2>Title</h2><img src="media/missing.png" alt="A">"#)
        #expect(ReferenceCheck.check(d).count == 1)
        #expect(Rules.standard.check(d).isEmpty)
    }
}
