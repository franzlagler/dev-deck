import Foundation
import Testing
@testable import DevDeckCore

/// Themes for designers: Studio (white space, large titles, one strong accent) and Weich (rounded, pastel).
@Suite("Studio und Weich")
struct StudioAndSoftTests {
    @Test func inTheLibrary() {
        #expect(ThemeLibrary.fixed.map(\.identifier).suffix(3) == ["studio", "soft", "signal"])
        for identifier in ["studio", "soft"] { #expect(ThemeLibrary.isFixed(identifier)) }
    }

    @Test func studioWithLargeNarrowTitles() {
        let s = ThemeLibrary.studio
        #expect(s.value("font-heading").hasPrefix("\"Inter\""))
        #expect(s.value("font-weight-heading") == "800")
        #expect(s.value("letter-spacing-heading") == "-0.03em")
        #expect(s.design("title-size") == "4xl" && s.design("title-valign") == "bottom")
        // Surfaces instead of borders: boxes are delimited only by their surface.
        #expect(s.value("border-width") == "0px")
        #expect(!s.isDark)
    }

    @Test func softRounded() {
        let w = ThemeLibrary.soft
        #expect(w.value("font-heading").hasPrefix("\"Inter\""))
        #expect(w.value("radius") == "24px")
        #expect(w.value("border-width") == "0px")
        #expect(w.design("title-align") == "center")
        #expect(!w.isDark)
    }

    @Test func namesTranslated() {
        Localization.$overwritten.withValue("en") {
            #expect(ThemeLibrary.studio.displayName == "Studio")
            #expect(ThemeLibrary.soft.displayName == "Soft")
        }
    }
}
