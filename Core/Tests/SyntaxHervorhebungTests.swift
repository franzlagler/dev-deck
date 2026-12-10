import Foundation
import Testing
@testable import DevDeckCore

@Suite("Syntaxhervorhebung")
struct SyntaxHervorhebungTests {
    let hervorhebung = SyntaxHervorhebung.shared

    @Test func swiftWirdEingefaerbt() throws {
        let html = try #require(hervorhebung.html(fuer: "let x = 42 // Antwort", sprache: "swift"))
        #expect(html.contains(#"<span class="hljs-keyword">let</span>"#))
        #expect(html.contains(#"<span class="hljs-number">42</span>"#))
        #expect(html.contains(#"<span class="hljs-comment">// Antwort</span>"#))
    }

    @Test func sonderzeichenWerdenMaskiert() throws {
        let html = try #require(hervorhebung.html(fuer: "let a: Array<Int> = [] // a < b && c", sprache: "swift"))
        #expect(html.contains("&lt;"))
        #expect(!html.contains("<Int>"))
    }

    @Test func textBleibtVollstaendigErhalten() throws {
        let code = "func gruss(_ name: String) -> String {\n    return \"Hallo, \\(name)!\" // <b>\n}"
        let html = try #require(hervorhebung.html(fuer: code, sprache: "swift"))
        #expect(HTMLFragment(html).wurzel.text == code)
    }

    @Test func unbekannteSpracheLiefertNil() {
        #expect(hervorhebung.html(fuer: "x", sprache: "klingonisch") == nil)
    }

    @Test func sprachkuerzelWerdenErkannt() {
        #expect(hervorhebung.kennt("ts"))
        #expect(hervorhebung.kennt("html"))
        #expect(hervorhebung.kennt("swift"))
        #expect(!hervorhebung.kennt("klingonisch"))
    }

    @Test func spracheListeEnthaeltGaengigeSprachen() {
        let sprachen = hervorhebung.sprachen
        for s in ["swift", "typescript", "python", "kotlin", "xml", "css", "json", "bash", "sql", "rust", "go"] {
            #expect(sprachen.contains(s), "\(s)")
        }
    }

    @Test func gleichzeitigeAufrufeSindSicher() async {
        await withTaskGroup(of: Bool.self) { gruppe in
            for i in 0..<20 {
                gruppe.addTask { SyntaxHervorhebung.shared.html(fuer: "let x\(i) = \(i)", sprache: "swift") != nil }
            }
            for await ok in gruppe { #expect(ok) }
        }
    }
}

@Suite("Hervorhebungsbereiche für den HTML-Editor")
struct HervorhebungsbereicheTests {
    @Test func bereicheTreffenDieRichtigenTextstellen() {
        let text = #"<p class="x">Größe &lt;</p>"#
        let bereiche = SyntaxHervorhebung.shared.bereiche(fuer: text, sprache: "xml")
        let ns = text as NSString
        func stellen(_ klasse: String) -> [String] {
            bereiche.filter { $0.klasse == klasse }.map { ns.substring(with: $0.bereich) }
        }
        #expect(stellen("hljs-name").contains("p"))
        #expect(stellen("hljs-attr") == ["class"])
        #expect(stellen("hljs-string") == [#""x""#])
    }

    @Test func bereicheBleibenBeiUmlautenUndEmojiKorrekt() {
        let text = "<!-- 🎉 Größe --><b>x</b>"
        let bereiche = SyntaxHervorhebung.shared.bereiche(fuer: text, sprache: "xml")
        let ns = text as NSString
        #expect(bereiche.contains { $0.klasse == "hljs-comment" && ns.substring(with: $0.bereich) == "<!-- 🎉 Größe -->" })
        #expect(bereiche.allSatisfy { NSMaxRange($0.bereich) <= ns.length })
    }

    @Test func unbekannteSpracheLiefertKeineBereiche() {
        #expect(SyntaxHervorhebung.shared.bereiche(fuer: "x", sprache: "klingonisch").isEmpty)
    }
}
