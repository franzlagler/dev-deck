import Foundation

/// Code blocks: `<pre><code class="language-…">` with plain, escaped code in the slide.
/// Coloring only happens on display (scaffold); the slide file stays free of color information.
public enum CodeBlock {
    /// HTML for a code block with the code taken over unchanged.
    /// `datei` appears as a header line (`data-file` on the `<pre>`), `zeilennummern` sets `data-line-numbers` on the `<code>`.
    public static func html(code: String, sprache: String?, schritte: [[Int]] = [], datei: String? = nil, zeilennummern: Bool = false) -> String {
        let dateiAttribut = datei.map { #" data-file="\#(maskiert($0).replacingOccurrences(of: "\"", with: "&quot;"))""# } ?? ""
        let nummernAttribut = zeilennummern ? " data-line-numbers" : ""
        let klasse = sprache.map { #" class="language-\#($0)""# } ?? ""
        let schrittAttribut = schritte.isEmpty ? "" : #" data-steps="\#(CodeSchritte.angabe(schritte))""#
        return "<pre\(dateiAttribut)><code\(klasse)\(nummernAttribut)\(schrittAttribut)>\(maskiert(code))</code></pre>"
    }

    static func maskiert(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    /// Colors all `<code class="language-…">` with plain text and splits code blocks with
    /// `data-steps` into lines; in the given step (starting at 1) its lines are highlighted.
    /// Code with its own markup stays unchanged, code without or with an unknown language stays uncolored.
    static func hebeHervor(in html: String, schritt: Int? = nil, hervorhebung: SyntaxHervorhebung = .shared) -> String {
        guard html.contains("<code") else { return html }
        var ziel: CodeSchritte.Schritt?
        if let schritt, schritt >= 1 {
            let alle = CodeSchritte.schritte(in: Slide(id: "_", html: html))
            if schritt <= alle.count { ziel = alle[schritt - 1] }
        }
        var index = -1
        return html.replacing(/<code\b([^>]*)>([\s\S]*?)<\/code>/) { treffer in
            index += 1
            let attribute = String(treffer.1)
            let inhalt = String(treffer.2)
            guard !inhalt.contains("<") else { return String(treffer.0) }
            var koerper: String?
            if let sprache = attribute.firstMatch(of: /(?:language|lang)-([\w+#.-]+)/)?.1 {
                koerper = hervorhebung.html(fuer: htmlDekodiert(inhalt), sprache: String(sprache))
            }
            let istDiff = attribute.firstMatch(of: /(?:language|lang)-diff\b/) != nil
            if attribute.contains("data-steps") || attribute.contains("data-line-numbers") || istDiff {
                let zeilen = ziel?.block == index ? Set(ziel!.zeilen) : []
                return "<code\(attribute)>\(mitZeilen(koerper ?? inhalt, hervorgehoben: zeilen, diff: istDiff))</code>"
            }
            guard let koerper else { return String(treffer.0) }
            return "<code\(attribute)>\(koerper)</code>"
        }
    }
}
