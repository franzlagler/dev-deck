import Foundation
import JavaScriptCore

/// Syntaxhervorhebung mit dem gebündelten highlight.js über JavaScriptCore (ADR 0006).
/// Läuft ohne WebView und ohne Netz; liefert HTML mit `hljs-…`-Klassen, deren Textinhalt
/// exakt dem Code entspricht.
public final class SyntaxHervorhebung: @unchecked Sendable {
    public static let shared = SyntaxHervorhebung()

    private let sperre = NSLock()
    private let kontext: JSContext?

    init() {
        let kontext = JSContext()
        if let url = Bundle.module.url(forResource: "highlight.min", withExtension: "js", subdirectory: "highlightjs"),
           let skript = try? String(contentsOf: url, encoding: .utf8) {
            kontext?.evaluateScript(skript)
        }
        let geladen = kontext?.evaluateScript("typeof hljs === 'object'")?.toBool() ?? false
        self.kontext = geladen ? kontext : nil
    }

    /// Kanonische Namen aller enthaltenen Sprachen, sortiert.
    public var sprachen: [String] {
        mitSperre {
            (kontext?.evaluateScript("hljs.listLanguages()")?.toArray() as? [String] ?? []).sorted()
        }
    }

    /// Ob die Sprache (oder ein Kürzel wie „ts“, „html“) bekannt ist.
    public func kennt(_ sprache: String) -> Bool {
        mitSperre {
            guard let kontext else { return false }
            kontext.setObject(sprache, forKeyedSubscript: "__sprache" as NSString)
            return kontext.evaluateScript("!!hljs.getLanguage(__sprache)")?.toBool() ?? false
        }
    }

    /// Eingefärbtes HTML für den Code; `nil`, wenn die Sprache unbekannt ist.
    public func html(fuer code: String, sprache: String) -> String? {
        mitSperre {
            guard let kontext else { return nil }
            kontext.setObject(sprache, forKeyedSubscript: "__sprache" as NSString)
            guard kontext.evaluateScript("!!hljs.getLanguage(__sprache)")?.toBool() == true else { return nil }
            kontext.setObject(code, forKeyedSubscript: "__code" as NSString)
            let ergebnis = kontext.evaluateScript(
                "hljs.highlight(__code, { language: __sprache, ignoreIllegals: true }).value")
            return ergebnis?.isString == true ? ergebnis?.toString() : nil
        }
    }

    /// Ein eingefärbter Textbereich (UTF-16, wie NSString/NSTextView) mit seiner highlight.js-Klasse.
    /// Verschachtelte Bereiche kommen nach ihrem äußeren, sodass innere Farben zuletzt gelten.
    public struct Bereich: Equatable, Sendable {
        public let bereich: NSRange
        public let klasse: String
    }

    /// Bereiche der Farbkategorien im Text, z. B. für ein eingefärbtes Textfeld.
    public func bereiche(fuer text: String, sprache: String) -> [Bereich] {
        guard let html = html(fuer: text, sprache: sprache) else { return [] }
        var ergebnis: [Bereich] = []
        var position = 0
        func besuche(_ element: HTMLElement) {
            let start = position
            for knoten in element.kinderKnoten {
                switch knoten {
                case .text(let t): position += t.utf16.count
                case .element(let kind): besuche(kind)
                }
            }
            if element.name == "span", let klasse = element.attribut("class")?.split(separator: " ").first.map(String.init) {
                ergebnis.append(Bereich(bereich: NSRange(location: start, length: position - start), klasse: klasse))
            }
        }
        besuche(HTMLFragment(html).wurzel)
        // Nach Start, bei gleichem Start die längeren (äußeren) zuerst.
        return ergebnis.sorted {
            $0.bereich.location != $1.bereich.location ? $0.bereich.location < $1.bereich.location : $0.bereich.length > $1.bereich.length
        }
    }

    private func mitSperre<T>(_ arbeit: () -> T) -> T {
        sperre.lock()
        defer { sperre.unlock() }
        return arbeit()
    }
}
