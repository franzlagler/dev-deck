import Foundation
import JavaScriptCore

/// Syntax highlighting with the bundled highlight.js via JavaScriptCore (ADR 0006).
/// Runs without a WebView and without network; returns HTML with `hljs-…` classes whose text content
/// exactly matches the code.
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

    /// Canonical names of all included languages, sorted.
    public var sprachen: [String] {
        mitSperre {
            (kontext?.evaluateScript("hljs.listLanguages()")?.toArray() as? [String] ?? []).sorted()
        }
    }

    /// Whether the language (or an abbreviation such as „ts“, „html“) is known.
    public func kennt(_ sprache: String) -> Bool {
        mitSperre {
            guard let kontext else { return false }
            kontext.setObject(sprache, forKeyedSubscript: "__sprache" as NSString)
            return kontext.evaluateScript("!!hljs.getLanguage(__sprache)")?.toBool() ?? false
        }
    }

    /// Colorized HTML for the code; `nil` if the language is unknown.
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

    /// A colorized text range (UTF-16, like NSString/NSTextView) with its highlight.js class.
    /// Nested ranges come after their outer one, so inner colors apply last.
    public struct Bereich: Equatable, Sendable {
        public let bereich: NSRange
        public let klasse: String
    }

    /// Ranges of the color categories in the text, e.g. for a colorized text field.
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
        // By start, for equal starts the longer (outer) ones first.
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
