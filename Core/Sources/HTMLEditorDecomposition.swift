import Foundation

/// Tolerant decomposition of HTML for syntax coloring in the editor. Unlike highlight.js, it understands
/// half-finished input: `<h2` without `>`, open attribute values and open comments are recognized immediately.
/// Contents of `<style>` and `<script>` are colored by highlight.js as CSS and JavaScript respectively.
/// Ranges are UTF-16-based (like NSString/NSTextView) and use the highlight.js class names.
public enum HTMLEditorDecomposition {
    public static func ranges(`for` text: String,
                                highlighting: SyntaxHighlighting = .shared) -> [SyntaxHighlighting.Range] {
        let z = Array(text.utf16)
        var result: [SyntaxHighlighting.Range] = []
        var i = 0

        func remember(_ start: Int, _ end: Int, _ className: String) {
            if end > start { result.append(.init(range: NSRange(location: start, length: end - start), className: className)) }
        }
        func startsWith(_ pattern: String, at pos: Int, withoutUpperLowercase: Bool = false) -> Bool {
            let m = Array((withoutUpperLowercase ? pattern.lowercased() : pattern).utf16)
            guard pos + m.count <= z.count else { return false }
            for k in 0..<m.count {
                var c = z[pos + k]
                if withoutUpperLowercase, c >= 65, c <= 90 { c += 32 }
                if c != m[k] { return false }
            }
            return true
        }
        func find(_ pattern: String, from pos: Int, withoutUpperLowercase: Bool = false) -> Int? {
            var p = pos
            while p < z.count {
                if startsWith(pattern, at: p, withoutUpperLowercase: withoutUpperLowercase) { return p }
                p += 1
            }
            return nil
        }
        func isLetter(_ c: UInt16) -> Bool { (c >= 65 && c <= 90) || (c >= 97 && c <= 122) }
        func isMonogram(_ c: UInt16) -> Bool {
            isLetter(c) || (c >= 48 && c <= 57) || c == 45 || c == 58 || c == 95 || c == 46
        }
        func isEmpty(_ c: UInt16) -> Bool { c == 32 || c == 9 || c == 10 || c == 13 }
        let smaller: UInt16 = 60, larger: UInt16 = 62, diagonal: UInt16 = 47, equal: UInt16 = 61
        let req: UInt16 = 34, apostrophe: UInt16 = 39, and: UInt16 = 38, newLine: UInt16 = 10

        while i < z.count {
            let c = z[i]

            // Comment, also open until the end.
            if startsWith("<!--", at: i) {
                let end = find("-->", from: i + 4).map { $0 + 3 } ?? z.count
                remember(i, end, "hljs-comment")
                i = end
                continue
            }
            // Doctype and other declarations.
            if startsWith("<!", at: i) {
                var end = i + 2
                while end < z.count, z[end] != larger, z[end] != smaller { end += 1 }
                if end < z.count, z[end] == larger { end += 1 }
                remember(i, end, "hljs-meta")
                i = end
                continue
            }
            // A lone „<“ (e.g. just typed, before end of line or another tag): color immediately.
            // Only „<“ followed by a space counts as text (a < b).
            if c == smaller, i + 1 < z.count, !isLetter(z[i + 1]), z[i + 1] != diagonal,
               z[i + 1] != 32, z[i + 1] != 9 {
                remember(i, i + 1, "hljs-tag")
                i += 1
                continue
            }
            // Tag: „<“ followed by a letter, „/“ or the end of the text.
            if c == smaller, i + 1 >= z.count || isLetter(z[i + 1]) || z[i + 1] == diagonal {
                let start = i
                i += 1
                let closing = i < z.count && z[i] == diagonal
                if closing { i += 1 }
                remember(start, i, "hljs-tag")

                let nameStart = i
                while i < z.count, isMonogram(z[i]) { i += 1 }
                remember(nameStart, i, "hljs-name")
                let name = String(utf16CodeUnits: Array(z[nameStart..<i]), count: i - nameStart).lowercased()

                var closed = false
                attribute: while i < z.count {
                    let a = z[i]
                    if isEmpty(a) { i += 1; continue }
                    if a == larger { remember(i, i + 1, "hljs-tag"); i += 1; closed = true; break attribute }
                    if a == diagonal, i + 1 < z.count, z[i + 1] == larger { remember(i, i + 2, "hljs-tag"); i += 2; break attribute }
                    if a == smaller { break attribute } // a new tag begins, this one was incomplete
                    if a == equal {
                        i += 1
                        while i < z.count, z[i] == 32 || z[i] == 9 { i += 1 }
                        guard i < z.count else { break attribute }
                        if z[i] == req || z[i] == apostrophe {
                            let quote = z[i]
                            let valueStart = i
                            i += 1
                            while i < z.count, z[i] != quote, z[i] != newLine { i += 1 }
                            let to = i < z.count && z[i] == quote
                            if to { i += 1 }
                            remember(valueStart, i, "hljs-string")
                            // Open value at end of line: the tag is unfinished, the next line is different content.
                            if !to { break attribute }
                        } else {
                            let valueStart = i
                            while i < z.count, !isEmpty(z[i]), z[i] != larger, z[i] != smaller { i += 1 }
                            remember(valueStart, i, "hljs-string")
                        }
                        continue
                    }
                    let attrStart = i
                    while i < z.count, !isEmpty(z[i]), z[i] != equal, z[i] != larger, z[i] != smaller,
                          z[i] != req, z[i] != apostrophe, !(z[i] == diagonal && i + 1 < z.count && z[i + 1] == larger) { i += 1 }
                    if i == attrStart { i += 1 } else { remember(attrStart, i, "hljs-attr") }
                }

                // Color the content of <style>/<script> as CSS and JavaScript respectively.
                if closed, !closing, name == "style" || name == "script" {
                    let contentStart = i
                    let contentEnd = find("</\(name)", from: i, withoutUpperLowercase: true) ?? z.count
                    if contentEnd > contentStart {
                        let content = String(utf16CodeUnits: Array(z[contentStart..<contentEnd]), count: contentEnd - contentStart)
                        let language = name == "style" ? "css" : "javascript"
                        for b in highlighting.ranges(for: content, language: language) {
                            remember(contentStart + b.range.location, contentStart + NSMaxRange(b.range), b.className)
                        }
                    }
                    i = contentEnd
                }
                continue
            }
            // Entities such as &lt; &amp; &#8212; &#x2014;
            if c == and {
                var e = i + 1
                if e < z.count, z[e] == 35 { // #
                    e += 1
                    if e < z.count, z[e] == 120 || z[e] == 88 { e += 1 }
                }
                let contentStart = e
                while e < z.count, isMonogram(z[e]), e - i < 32 { e += 1 }
                if e > contentStart, e < z.count, z[e] == 59 { // ;
                    remember(i, e + 1, "hljs-number")
                    i = e + 1
                    continue
                }
            }
            i += 1
        }
        return result
    }
}
