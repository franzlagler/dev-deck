import Foundation
import Testing
@testable import DevDeckCore

/// Nested lists in the speaker notes: two spaces per level, like indenting with Tab in the editor.
@Suite("Verschachtelte Listen in den Notizen")
struct NestedNoteListsTests {
    @Test func subpointsAreIndented() {
        #expect(NotesHTML.html("- A\n  - B\n  - C\n- D") == "<ul><li>A<ul><li>B</li><li>C</li></ul></li><li>D</li></ul>")
        #expect(NotesHTML.html("1. A\n  - B\n2. C") == "<ol><li>A<ul><li>B</li></ul></li><li>C</li></ol>")
    }

    @Test func flatListenRemainLikeBefore() {
        #expect(NotesHTML.html("- A\n- B") == "<ul><li>A</li><li>B</li></ul>")
        #expect(NotesHTML.html("1. A\n2. B") == "<ol><li>A</li><li>B</li></ol>")
    }

    @Test func stageDirectionsRemainText() {
        #expect(NotesHTML.html("Dann [Pause]") == "<p>Dann [Pause]</p>")
    }
}
