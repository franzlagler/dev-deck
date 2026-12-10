import Testing
@testable import DevDeckCore

@Suite("Aufzählungen")
struct ListenTests {
    private let style = SlidesScaffold.slidesStyle

    @Test func characterFlushWithTheTitleAndHangingIndent() {
        #expect(style.contains("list-style: none; padding-left: 0;"))
        #expect(style.contains("position: relative; padding-left: 1.1em;"))
        #expect(style.contains(#"content: "•" / ""; position: absolute; left: 0;"#))
    }

    @Test func numbersCountThemselves() {
        #expect(style.contains("counter-reset: liste;"))
        #expect(style.contains(#"content: counter(liste) "." / ""; position: absolute; left: 0;"#))
    }

    @Test func nestedLevelsHaveOwnCharacter() {
        #expect(style.contains(#"content: "◦" / """#))
        #expect(style.contains(#"content: "▪" / """#))
    }

    @Test func buildingBlocksAndAgendaKeepTheirAppearance() {
        #expect(style.contains(":not(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid, .hierarchy, .agenda, .columns, .columns-2-1, .columns-1-2, .hierarchy *)"))
    }

    @Test func characterAreNotReadAloud() {
        for hits in style.matches(of: /content: [^;]*;/) where hits.0.contains("•") || hits.0.contains("counter(liste)") {
            #expect(hits.0.contains(#"/ """#), "\(hits.0)")
        }
    }
}
