import Foundation
import Testing
@testable import DevDeckCore

/// Checks every built-in Theme – as soon as any are registered.
@Suite("Mitgelieferte Themes")
struct BundledThemesTests {
    @Test(arguments: ThemeLibrary.fixed)
    func withoutContrastFindings(_ theme: Theme) {
        var slides = DesignSchema.ranges.map { DesignSchema.sampleSlide(for: $0) }
        slides += ["Title slide", "Section"].map { DesignSchema.sampleSlide(for: $0, withBackgroundImage: true) }
        // The note „Prüfe selbst“ on an unchanged image (ADR 0029) belongs to the Theme's image: whether the text on it is
        // legible is checked by „Titelhintergründe der Themes“ against the image itself.
        let findings = Rules.standard.check(Deck(language: "de", slides: slides, theme: theme)).filter { $0.rule != .textOnImage }
        #expect(findings.isEmpty, "\(theme.name): \(findings.map(\.message))")
    }

    /// Section has no background of its own: it sits on the same one as the Titelfolie.
    @Test(arguments: ThemeLibrary.fixed)
    func sectionHasTheBackgroundTheTitleSlide(_ theme: Theme) {
        #expect(theme.ownBackground("section-background") == theme.ownBackground("title-background"), "\(theme.name)")
        #expect(theme.design("section-background") == theme.design("title-background"), "\(theme.name)")
    }

    @Test(arguments: ThemeLibrary.fixed)
    func onlyValidValues(_ theme: Theme) {
        for (token, value) in theme.values {
            #expect(TokenSchema.token(token)?.check(value) == nil, "\(theme.name): \(token) = \(value)")
        }
    }

    @Test(arguments: ThemeLibrary.fixed)
    func fontsFallOnSystemFontsBack(_ theme: Theme) {
        for token in ["font-heading", "font-body", "font-code"] {
            let last = theme.value(token).split(separator: ",").last?.trimmingCharacters(in: .whitespaces) ?? ""
            #expect(["sans-serif", "serif", "monospace", "-apple-system"].contains(last) || last.hasSuffix("system-ui"), "\(theme.name): \(token)")
        }
    }

    /// The six series colors of the charts: each is clearly distinguishable from the background (3 : 1) and none equals another.
    @Test(arguments: ThemeLibrary.fixed)
    func chartColorsAreUniqueAndHighContrast(_ theme: Theme) throws {
        let background = try #require(RGBColor(css: theme.value("color-background")))
        let rows = try (1...6).map { try #require(RGBColor(css: theme.value("color-chart-\($0)")), "\(theme.name): Reihe \($0)") }
        for (number, color) in rows.enumerated() {
            #expect(color.contrast(to: background) >= 3, "\(theme.name): Reihe \(number + 1)")
        }
        #expect(Set(rows.map(\.hex)).count == 6, "\(theme.name): doppelte Reihenfarbe")
        // Series 2 to 6 are neither the text color nor a status color (success, warning, error).
        let status = ["color-text", "color-success", "color-warning", "color-error"].compactMap { RGBColor(css: theme.value($0))?.hex }
        // Series 1 is the accent and may equal a status color (Terminal: green).
        for (number, color) in rows.enumerated().dropFirst() {
            #expect(!status.contains(color.hex), "\(theme.name): Reihe \(number + 1) gleicht Text- oder Statusfarbe")
        }
    }

    @Test func idsAreUnique() {
        let ids = ThemeLibrary.bundled.map(\.identifier) + [ThemeLibrary.standardIdentifier]
        #expect(Set(ids).count == ids.count)
    }

    @Test func fixedAreStandardAndBundled() throws {
        var library = ThemeLibrary()
        #expect(ThemeLibrary.isFixed(ThemeLibrary.standardIdentifier))
        #expect(library.all.map(\.identifier) == [ThemeLibrary.standardIdentifier] + ThemeLibrary.bundled.map(\.identifier))
        let own = library.new(name: "Own")
        #expect(!ThemeLibrary.isFixed(own.identifier))
        // A duplicate also takes over the backgrounds of the Vorlagen.
        var source = own
        source.backgrounds = ["title-background": .color("#0b2e59")]
        source.designValues["title-background"] = "color"
        try library.save(source)
        #expect(try library.duplicate(source.identifier, name: "Copy").backgrounds == source.backgrounds)
    }
}
