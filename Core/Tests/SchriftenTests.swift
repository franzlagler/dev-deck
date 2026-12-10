import Foundation
import Testing
@testable import DevDeckCore

/// Bundled fonts (ADR 0078): Inter and JetBrains Mono, so that every installation renders the same.
@Suite("Mitgelieferte Schriften")
struct FontsTests {
    @Test func theFilesAreInBundle() {
        for name in ["Inter.ttf", "JetBrainsMono-Regular.ttf", "JetBrainsMono-Bold.ttf", "JetBrainsMono-Italic.ttf"] {
            #expect((Fonts.all["schriften/\(name)"]?.count ?? 0) > 100_000, "\(name)")
        }
        // The license texts sit next to them (SIL Open Font License).
        for license in ["ofl-inter", "ofl-jet-brains-mono"] {
            let url = Bundle.module.url(forResource: license, withExtension: "txt", subdirectory: "fonts")
            #expect(url != nil, "\(license)")
        }
    }

    @Test func theScaffoldLoadsItWithFontFace() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains(#"@font-face { font-family: "Inter"; src: url("schriften/Inter.ttf") format("truetype"); font-weight: 100 900;"#))
        #expect(style.contains(#"font-family: "JetBrains Mono"; src: url("schriften/JetBrainsMono-Regular.ttf")"#))
        #expect(style.contains(#"url("schriften/JetBrainsMono-Bold.ttf")"#) && style.contains(#"font-style: italic"#))
    }

    @Test func previewAndExportDeliverIt() {
        let deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        #expect(deck.mediaForDisplay["schriften/Inter.ttf"] != nil)
        let export = HTMLExport.files(for: deck)
        #expect(export["schriften/Inter.ttf"] != nil && export["schriften/JetBrainsMono-Regular.ttf"] != nil)
        #expect(export["schriften/OFL-Inter.txt"] != nil && export["schriften/OFL-JetBrainsMono.txt"] != nil)
    }

    @Test func allBundledThemesUseIt() {
        for theme in [ThemeLibrary.light] + ThemeLibrary.bundled {
            #expect(theme.value("font-body").hasPrefix("\"Inter\""), "\(theme.identifier)")
            #expect(["\"Inter\"", "\"Inter Tight\"", "\"JetBrains Mono\""].contains { theme.value("font-heading").hasPrefix($0) }, "\(theme.identifier)")
            #expect(theme.value("font-code").hasPrefix("\"JetBrains Mono\""), "\(theme.identifier)")
            #expect(!theme.value("font-body").contains("SF Pro") && !theme.value("font-code").contains("SF Mono"), "\(theme.identifier)")
        }
    }
}
