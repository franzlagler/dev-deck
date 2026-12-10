import Foundation
import Testing
@testable import DevDeckCore

/// Verschachtelte Listen in den Speaker Notes: zwei Leerzeichen je Ebene, wie beim Einrücken mit Tab im Editor.
@Suite("Verschachtelte Listen in den Notizen")
struct VerschachtelteNotizlistenTests {
    @Test func unterpunkteWerdenEingerueckt() {
        #expect(NotizenHTML.html("- A\n  - B\n  - C\n- D") == "<ul><li>A<ul><li>B</li><li>C</li></ul></li><li>D</li></ul>")
        #expect(NotizenHTML.html("1. A\n  - B\n2. C") == "<ol><li>A<ul><li>B</li></ul></li><li>C</li></ol>")
    }

    @Test func flacheListenBleibenWieBisher() {
        #expect(NotizenHTML.html("- A\n- B") == "<ul><li>A</li><li>B</li></ul>")
        #expect(NotizenHTML.html("1. A\n2. B") == "<ol><li>A</li><li>B</li></ol>")
    }

    @Test func regieanweisungenBleibenText() {
        #expect(NotizenHTML.html("Dann [Pause]") == "<p>Dann [Pause]</p>")
    }
}
