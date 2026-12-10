import Foundation
import Testing
@testable import DevDeckCore

/// Developer mode: the built-in Themes can be changed temporarily (ADR 0060). Only the difference to the original is saved;
/// afterwards they are locked again, the changes continue to apply until they are adopted into the source code.
@Suite("Änderungen an mitgelieferten Themes")
struct ThemeChangesTests {
    private var light: Theme { ThemeLibrary.fixedOriginals[0] }

    private func changed(_ change: (inout Theme) -> Void) -> Theme {
        var t = light
        change(&t)
        return t
    }

    @Test func onlyTheDifferenceIsStored() {
        var a = ThemeChanges()
        a.save(changed { $0.values["color-accent"] = "#0050a0" }, original: light)
        #expect(a.byIdentifier[light.identifier]?.values == ["color-accent": "#0050a0"])
        #expect(a.byIdentifier[light.identifier]?.design.isEmpty == true)
    }

    @Test func sameThemeDeletesTheEntry() {
        var a = ThemeChanges()
        a.save(changed { $0.values["color-accent"] = "#0050a0" }, original: light)
        a.save(light, original: light)
        #expect(a.byIdentifier[light.identifier] == nil)
    }

    @Test func designAndRemovedValues() {
        var a = ThemeChanges()
        let new = changed {
            $0.designValues["title-align"] = "center"
            $0.values["color-info"] = nil
        }
        a.save(new, original: light)
        let e = a.byIdentifier[light.identifier]
        #expect(e?.design == ["title-align": "center"])
        #expect(e?.removed == ["color-info"])
    }

    @Test func appliedExistsTheChangedTheme() {
        var a = ThemeChanges()
        let new = changed {
            $0.values["color-accent"] = "#0050a0"
            $0.values["color-info"] = nil
            $0.designValues["title-align"] = "center"
        }
        a.save(new, original: light)
        let t = a.applied(on: light)
        #expect(t.values["color-accent"] == "#0050a0")
        #expect(t.values["color-info"] == nil)
        #expect(t.designValues["title-align"] == "center")
        // Everything else stays, including identifier, name and version.
        #expect(t.values["color-text"] == light.values["color-text"] && t.identifier == light.identifier)
    }

    /// Decks with a copy of the Theme are offered the change as an update: every change raises the version.
    @Test func eachChangeHighlightsTheVersion() {
        var a = ThemeChanges()
        a.save(changed { $0.values["color-accent"] = "#0050a0" }, original: light)
        #expect(a.applied(on: light).version == light.version + 1)
        a.save(changed { $0.values["color-accent"] = "#004a94" }, original: light)
        #expect(a.applied(on: light).version == light.version + 2)
    }

    @Test func otherThemesRemainUntouched() {
        var a = ThemeChanges()
        a.save(changed { $0.values["color-accent"] = "#0050a0" }, original: light)
        let dark = ThemeLibrary.fixedOriginals[1]
        #expect(a.applied(on: dark) == dark)
    }

    @Test func reset() {
        var a = ThemeChanges()
        a.save(changed { $0.values["color-accent"] = "#0050a0" }, original: light)
        a.setBack(light.identifier)
        #expect(a.applied(on: light) == light)
    }

    @Test func libraryShowsTheChanges() {
        var a = ThemeChanges()
        a.save(changed { $0.values["color-accent"] = "#0050a0" }, original: light)
        ThemeOverrides.$replacement.withValue(a) {
            #expect(ThemeLibrary().theme(light.identifier)?.values["color-accent"] == "#0050a0")
            #expect(ThemeLibrary.fixed.count == ThemeLibrary.fixedOriginals.count)
        }
        #expect(ThemeLibrary().theme(light.identifier) == light)
    }

    @Test func fixedThemesRemainForTheLibraryLocked() {
        var b = ThemeLibrary()
        #expect(throws: ThemeLibraryError.standardImmutable) { try b.save(light) }
    }

    @Test func copyTextListsTheChanges() {
        var a = ThemeChanges()
        a.save(changed {
            $0.values["color-accent"] = "#0050a0"
            $0.designValues["title-align"] = "center"
        }, original: light)
        let text = a.copyText()
        #expect(text.contains("Light"))
        #expect(text.contains("\"color-accent\": \"#0050a0\""))
        #expect(text.contains("\"title-align\": \"center\""))
        #expect(ThemeChanges().copyText().isEmpty)
    }

    @Test func survivesTheSave() throws {
        var a = ThemeChanges()
        a.save(changed { $0.values["color-accent"] = "#0050a0" }, original: light)
        #expect(try ThemeChanges(data: a.data) == a)
    }
}
