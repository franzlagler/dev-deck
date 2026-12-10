import Foundation
import Testing
@testable import DevDeckCore

@Suite("theme-library")
struct ThemeLibraryTests {
    @Test func standardIsAlwaysDaAndImmutable() {
        var b = ThemeLibrary()
        // “Light” carries the identifier of the former “Standard” (ADR 0025).
        #expect(b.all.first == ThemeLibrary.light)
        #expect(ThemeLibrary.light.identifier == ThemeLibrary.standardIdentifier)
        var changed = ThemeLibrary.light
        changed.values["color-text"] = "#000000"
        #expect(throws: ThemeLibraryError.standardImmutable) { try b.save(changed) }
        #expect(throws: ThemeLibraryError.standardImmutable) { try b.delete(ThemeLibrary.standardIdentifier) }
    }

    @Test func newThemeHasOwnIdentifierAndVersion1() {
        var b = ThemeLibrary()
        let t = b.new(name: "Firma")
        #expect(t.version == 1)
        #expect(t.identifier != ThemeLibrary.standardIdentifier)
        #expect(b.all.map(\.name) == ["Light"] + ThemeLibrary.bundled.map(\.name) + ["Firma"])
    }

    @Test func saveIncreasesVersion() throws {
        var b = ThemeLibrary()
        var t = b.new(name: "Firma")
        t.values["color-accent"] = "#004488"
        try b.save(t)
        #expect(b.theme(t.identifier)?.version == 2)
        #expect(b.theme(t.identifier)?.values["color-accent"] == "#004488")
    }

    @Test func duplicateGeneratesIndependentCopy() throws {
        var b = ThemeLibrary()
        var t = b.new(name: "Firma")
        t.values["color-accent"] = "#004488"
        try b.save(t)
        let copy = try b.duplicate(t.identifier, name: "Company green")
        #expect(copy.identifier != t.identifier)
        #expect(copy.version == 1)
        #expect(copy.values == b.theme(t.identifier)?.values)
        #expect(try b.duplicate(ThemeLibrary.standardIdentifier, name: "Mein Hell").values == ThemeLibrary.light.values)
    }

    @Test func renameAndDelete() throws {
        var b = ThemeLibrary()
        let t = b.new(name: "Firma")
        try b.rename(t.identifier, in: "Firma 2026")
        #expect(b.theme(t.identifier)?.name == "Firma 2026")
        try b.delete(t.identifier)
        #expect(b.theme(t.identifier) == nil)
    }

    @Test func statusAThemeCopy() throws {
        var b = ThemeLibrary()
        let t = b.new(name: "Firma")
        let copy = b.theme(t.identifier)!
        #expect(b.status(of: copy) == .current)

        var new = copy
        new.values["font-body"] = "Inter, sans-serif"
        try b.save(new)
        #expect(b.status(of: copy) == .updateAvailable(b.theme(t.identifier)!))

        try b.delete(t.identifier)
        #expect(b.status(of: copy) == .notInLibrary)
        #expect(b.status(of: ThemeLibrary.light) == .current)
    }

    @Test func foreignThemeAdopt() {
        var b = ThemeLibrary()
        let foreign = Theme(name: "Kollegin", values: ["color-accent": "#aa0055"], identifier: "foreign-1", version: 7)
        #expect(b.status(of: foreign) == .notInLibrary)
        b.adopt(foreign)
        #expect(b.theme("foreign-1") == foreign)
        #expect(b.status(of: foreign) == .current)
    }

    @Test func libraryAllowsItselfSaveAndLoading() throws {
        var b = ThemeLibrary()
        _ = b.new(name: "Firma")
        let data = try JSONEncoder().encode(b)
        #expect(try JSONDecoder().decode(ThemeLibrary.self, from: data) == b)
    }
}

@Suite("Theme origin in the deck")
struct ThemeOriginTests {
    @Test func originStaysOnSavePreserved() throws {
        let theme = Theme(name: "Firma", values: [:], identifier: "abc", version: 3)
        let deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")], theme: theme)
        let read = try Deck(package: deck.package())
        #expect(read.theme.identifier == "abc")
        #expect(read.theme.version == 3)
    }

    @Test func oldThemeWithoutIdentifierGetsA() throws {
        let json = ##"{"name":"Alt","schemaVersion":1,"values":{"color-accent":"#004488"}}"##
        let theme = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(!theme.identifier.isEmpty)
        #expect(theme.identifier != ThemeLibrary.standardIdentifier)
        #expect(theme.version == 1)
    }

    @Test func oldStandardThemeStaysStandard() throws {
        let json = #"{"name":"Standard","schemaVersion":1,"values":{}}"#
        #expect(try JSONDecoder().decode(Theme.self, from: Data(json.utf8)).identifier == ThemeLibrary.standardIdentifier)
    }
}
