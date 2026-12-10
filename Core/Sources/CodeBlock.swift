import Foundation

/// Code blocks: `<pre><code class="language-…">` with plain, escaped code in the slide.
/// Coloring only happens on display (scaffold); the slide file stays free of color information.
public enum CodeBlock {
    /// HTML for a code block with the code taken over unchanged.
    /// `datei` appears as a header line (`data-file` on the `<pre>`), `zeilennummern` sets `data-line-numbers` on the `<code>`.
    public static func html(code: String, language: String?, steps: [[Int]] = [], file: String? = nil, lineNumbers: Bool = false) -> String {
        let fileAttribute = file.map { #" data-file="\#(masked($0).replacingOccurrences(of: "\"", with: "&quot;"))""# } ?? ""
        let numbersAttribute = lineNumbers ? " data-line-numbers" : ""
        let className = language.map { #" class="language-\#($0)""# } ?? ""
        let stepAttribute = steps.isEmpty ? "" : #" data-steps="\#(CodeSteps.specification(steps))""#
        return "<pre\(fileAttribute)><code\(className)\(numbersAttribute)\(stepAttribute)>\(masked(code))</code></pre>"
    }

    static func masked(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    /// Colors all `<code class="language-…">` with plain text and splits code blocks with
    /// `data-steps` into lines; in the given step (starting at 1) its lines are highlighted.
    /// Code with its own markup stays unchanged, code without or with an unknown language stays uncolored.
    static func highlightHighlight(in html: String, step: Int? = nil, highlighting: SyntaxHighlighting = .shared) -> String {
        guard html.contains("<code") else { return html }
        var target: CodeSteps.Step?
        if let step, step >= 1 {
            let all = CodeSteps.steps(in: Slide(id: "_", html: html))
            if step <= all.count { target = all[step - 1] }
        }
        var index = -1
        return html.replacing(/<code\b([^>]*)>([\s\S]*?)<\/code>/) { hits in
            index += 1
            let attribute = String(hits.1)
            let content = String(hits.2)
            guard !content.contains("<") else { return String(hits.0) }
            var body: String?
            if let language = attribute.firstMatch(of: /(?:language|lang)-([\w+#.-]+)/)?.1 {
                body = highlighting.html(for: htmlDecoded(content), language: String(language))
            }
            let isDiff = attribute.firstMatch(of: /(?:language|lang)-diff\b/) != nil
            if attribute.contains("data-steps") || attribute.contains("data-line-numbers") || isDiff {
                let lines = target?.block == index ? Set(target!.lines) : []
                return "<code\(attribute)>\(withLines(body ?? content, highlighted: lines, diff: isDiff))</code>"
            }
            guard let body else { return String(hits.0) }
            return "<code\(attribute)>\(body)</code>"
        }
    }
}
