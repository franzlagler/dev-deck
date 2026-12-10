import Foundation
import Testing
@testable import DevDeckCore

@Suite("Textalternative eines Mediums")
struct MediumTextAlternativeTests {
    private func deck() -> Deck {
        var d = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        d.addMediumAdd(fileName: "logo.png", data: Data([1]))
        return d
    }

    @Test func newMediumHasNoTextAlternative() {
        #expect(deck().textAlternative(ofMedium: "logo.png") == TextAlternative())
    }

    @Test func imageHTMLContainsTheTextAlternative() {
        var d = deck()
        d.setTextAlternative(TextAlternative(text: "Logo der Firma \"Beispiel\" & Co"), forMedium: "logo.png")
        let html = d.imageHTML(forMedium: "logo.png")
        #expect(html == #"<img src="medien/logo.png" alt="Logo der Firma &quot;Beispiel&quot; &amp; Co">"#)
        #expect(Rules.standard.check(Slide(id: "s", html: "<h2>S</h2>" + html)).isEmpty)
    }

    @Test func decorativeMedium() {
        var d = deck()
        d.setTextAlternative(TextAlternative(text: "irrelevant", decorative: true), forMedium: "logo.png")
        let html = d.imageHTML(forMedium: "logo.png")
        #expect(html == #"<img src="medien/logo.png" alt="">"#)
        #expect(Rules.standard.check(Slide(id: "s", html: "<h2>S</h2>" + html)).isEmpty)
    }

    @Test func withoutTextAlternativeReportsRule3() {
        let html = deck().imageHTML(forMedium: "logo.png")
        // Without a text alternative alt is omitted – the rule „Textalternativen“ requires it (alt="" would mean „dekorativ“).
        #expect(html == #"<img src="medien/logo.png">"#)
        #expect(Rules.standard.check(Slide(id: "s", html: "<h2>S</h2>" + html)).map(\.rule) == [.textAlternative])
    }

    @Test func referenceWithSpecialCharactersInNames() {
        #expect(Deck(language: "de", slides: []).imageHTML(forMedium: "a&b.png").hasPrefix(#"<img src="medien/a&amp;b.png""#))
    }

    @Test func isInPackageStored() throws {
        var d = deck()
        d.setTextAlternative(TextAlternative(text: "Logo"), forMedium: "logo.png")
        let loaded = try Deck(package: d.package())
        #expect(loaded.textAlternative(ofMedium: "logo.png") == TextAlternative(text: "Logo"))
        #expect(loaded == d)
    }

    @Test func emptyTextAlternativeIsNotStored() {
        var d = deck()
        d.setTextAlternative(TextAlternative(text: "Logo"), forMedium: "logo.png")
        d.setTextAlternative(TextAlternative(), forMedium: "logo.png")
        #expect(d.textAlternatives.isEmpty)
    }

    @Test func oldPackageWithoutTextAlternatives() throws {
        let manifest = #"{"sprache":"de","slides":["a"]}"#
        let package = FileWrapper(directoryWithFileWrappers: [
            "manifest.json": FileWrapper(regularFileWithContents: Data(manifest.utf8)),
            "slides": FileWrapper(directoryWithFileWrappers: ["a.html": FileWrapper(regularFileWithContents: Data("<h2>A</h2>".utf8))]),
        ])
        #expect(try Deck(package: package).textAlternatives.isEmpty)
    }

    @Test func deleteRemovedAlsoTheTextAlternative() {
        var d = deck()
        d.setTextAlternative(TextAlternative(text: "Logo"), forMedium: "logo.png")
        d.deleteMedium("logo.png")
        #expect(d.textAlternatives.isEmpty)
    }
}

@Suite("Medium umbenennen")
struct MediumRenameTests {
    private func deck() -> Deck {
        var d = Deck(language: "de", slides: [Slide(id: "a", html: #"<h2>A</h2><img src="medien/logo.png" alt="Logo">"#)])
        d.addMediumAdd(fileName: "logo.png", data: Data([1]))
        d.addMediumAdd(fileName: "foto.jpg", data: Data([2]))
        d.setTextAlternative(TextAlternative(text: "Logo"), forMedium: "logo.png")
        return d
    }

    @Test func nameIsUnifiedAndEndingStays() throws {
        var d = deck()
        let new = try d.renameMediumFor("logo.png", in: "Firmen Logo")
        #expect(new == "firmen-logo.png")
        #expect(d.media["firmen-logo.png"] == Data([1]))
        #expect(d.media["logo.png"] == nil)
        #expect(d.textAlternative(ofMedium: "firmen-logo.png") == TextAlternative(text: "Logo"))
    }

    @Test func givenEndingIsIgnored() throws {
        var d = deck()
        #expect(try d.renameMediumFor("logo.png", in: "marke.svg") == "marke.png")
    }

    @Test func referencesInSlidesRemainUnchanged() throws {
        var d = deck()
        try d.renameMediumFor("logo.png", in: "mark")
        #expect(d.slides[0].html.contains("medien/logo.png"))
        #expect(ReferenceCheck.check(d).map(\.reference) == ["medien/logo.png"])
    }

    @Test func assignedNameIsError() {
        var d = deck()
        d.addMediumAdd(fileName: "marke.jpg", data: Data([3]))
        #expect(throws: MediaError.nameAssigned("marke.jpg")) { try d.renameMediumFor("foto.jpg", in: "Mark") }
    }

    @Test func sameNameChangesNothing() throws {
        var d = deck()
        let before = d
        #expect(try d.renameMediumFor("foto.jpg", in: "foto") == "foto.jpg")
        #expect(d == before)
    }

    @Test func emptyNameIsError() {
        var d = deck()
        #expect(throws: MediaError.nameEmpty) { try d.renameMediumFor("logo.png", in: " ?! ") }
    }
}

@Suite("Agent sieht Textalternativen")
struct AgentMediaTests {
    @Test func mediaListNamesTextAlternative() {
        var d = Deck(language: "de", slides: [])
        d.addMediumAdd(fileName: "logo.png", data: Data([1]))
        d.setTextAlternative(TextAlternative(text: "Logo der Firma"), forMedium: "logo.png")
        var w = AgentTools()
        let result = w.runFrom(name: "media_list", input: [:], deck: &d)
        let medium = result.content["media"]?.list?.first
        #expect(medium?["textAlternative"]?.text == "Logo der Firma")
        #expect(medium?["decorative"]?.bool == false)
        #expect(medium?["img"]?.text == #"<img src="medien/logo.png" alt="Logo der Firma">"#)
    }
}
