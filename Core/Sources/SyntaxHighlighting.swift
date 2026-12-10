import Foundation
import JavaScriptCore

/// Syntax highlighting with the bundled highlight.js via JavaScriptCore (ADR 0006).
/// Runs without a WebView and without network; returns HTML with `hljs-…` classes whose text content
/// exactly matches the code.
public final class SyntaxHighlighting: @unchecked Sendable {
    public static let shared = SyntaxHighlighting()

    private let lock = NSLock()
    private let context: JSContext?

    init() {
        let context = JSContext()
        if let url = Bundle.module.url(forResource: "highlight.min", withExtension: "js", subdirectory: "highlightjs"),
           let script = try? String(contentsOf: url, encoding: .utf8) {
            context?.evaluateScript(script)
        }
        let loaded = context?.evaluateScript("typeof hljs === 'object'")?.toBool() ?? false
        self.context = loaded ? context : nil
    }

    /// Canonical names of all included languages, sorted.
    public var languages: [String] {
        withLock {
            (context?.evaluateScript("hljs.listLanguages()")?.toArray() as? [String] ?? []).sorted()
        }
    }

    /// Whether the language (or an abbreviation such as “ts”, “html”) is known.
    public func knows(_ language: String) -> Bool {
        withLock {
            guard let context else { return false }
            context.setObject(language, forKeyedSubscript: "__language" as NSString)
            return context.evaluateScript("!!hljs.getLanguage(__language)")?.toBool() ?? false
        }
    }

    /// Colorized HTML for the code; `nil` if the language is unknown.
    public func html(`for` code: String, language: String) -> String? {
        withLock {
            guard let context else { return nil }
            context.setObject(language, forKeyedSubscript: "__language" as NSString)
            guard context.evaluateScript("!!hljs.getLanguage(__language)")?.toBool() == true else { return nil }
            context.setObject(code, forKeyedSubscript: "__code" as NSString)
            let result = context.evaluateScript(
                "hljs.highlight(__code, { language: __language, ignoreIllegals: true }).value")
            return result?.isString == true ? result?.toString() : nil
        }
    }

    /// A colorized text range (UTF-16, like NSString/NSTextView) with its highlight.js class.
    /// Nested ranges come after their outer one, so inner colors apply last.
    public struct Range: Equatable, Sendable {
        public let range: NSRange
        public let className: String
    }

    /// Ranges of the color categories in the text, e.g. for a colorized text field.
    public func ranges(`for` text: String, language: String) -> [Range] {
        guard let html = html(for: text, language: language) else { return [] }
        var result: [Range] = []
        var position = 0
        func visit(_ element: HTMLElement) {
            let start = position
            for node in element.childrenNode {
                switch node {
                case .text(let t): position += t.utf16.count
                case .element(let kind): visit(kind)
                }
            }
            if element.name == "span", let className = element.attribute("class")?.split(separator: " ").first.map(String.init) {
                result.append(Range(range: NSRange(location: start, length: position - start), className: className))
            }
        }
        visit(HTMLFragment(html).root)
        // By start, for equal starts the longer (outer) ones first.
        return result.sorted {
            $0.range.location != $1.range.location ? $0.range.location < $1.range.location : $0.range.length > $1.range.length
        }
    }

    private func withLock<T>(_ work: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return work()
    }
}
