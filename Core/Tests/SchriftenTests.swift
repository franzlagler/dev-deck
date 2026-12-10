import Foundation
import Testing
@testable import DevDeckCore

/// Mitgelieferte Schriften (ADR 0078): Inter und JetBrains Mono, damit jede Installation dasselbe Bild liefert.
@Suite("Mitgelieferte Schriften")
struct SchriftenTests {
    @Test func dieDateienSindImPaket() {
        for name in ["Inter.ttf", "JetBrainsMono-Regular.ttf", "JetBrainsMono-Bold.ttf", "JetBrainsMono-Italic.ttf"] {
            #expect((Schriften.alle["schriften/\(name)"]?.count ?? 0) > 100_000, "\(name)")
        }
        // Lizenztexte liegen daneben (SIL Open Font License).
        for lizenz in ["OFL-Inter", "OFL-JetBrainsMono"] {
            let url = Bundle.module.url(forResource: lizenz, withExtension: "txt", subdirectory: "schriften")
            #expect(url != nil, "\(lizenz)")
        }
    }

    @Test func dasGeruestLaedtSieMitFontFace() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains(#"@font-face { font-family: "Inter"; src: url("schriften/Inter.ttf") format("truetype"); font-weight: 100 900;"#))
        #expect(stil.contains(#"font-family: "JetBrains Mono"; src: url("schriften/JetBrainsMono-Regular.ttf")"#))
        #expect(stil.contains(#"url("schriften/JetBrainsMono-Bold.ttf")"#) && stil.contains(#"font-style: italic"#))
    }

    @Test func vorschauUndExportLiefernSie() {
        let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        #expect(deck.medienFuerAnzeige["schriften/Inter.ttf"] != nil)
        let export = HTMLExport.dateien(fuer: deck)
        #expect(export["schriften/Inter.ttf"] != nil && export["schriften/JetBrainsMono-Regular.ttf"] != nil)
        #expect(export["schriften/OFL-Inter.txt"] != nil && export["schriften/OFL-JetBrainsMono.txt"] != nil)
    }

    @Test func alleMitgeliefertenThemesNutzenSie() {
        for theme in [ThemeBibliothek.hell] + ThemeBibliothek.mitgeliefert {
            #expect(theme.wert("font-body").hasPrefix("\"Inter\""), "\(theme.kennung)")
            #expect(["\"Inter\"", "\"Inter Tight\"", "\"JetBrains Mono\""].contains { theme.wert("font-heading").hasPrefix($0) }, "\(theme.kennung)")
            #expect(theme.wert("font-code").hasPrefix("\"JetBrains Mono\""), "\(theme.kennung)")
            #expect(!theme.wert("font-body").contains("SF Pro") && !theme.wert("font-code").contains("SF Mono"), "\(theme.kennung)")
        }
    }
}
