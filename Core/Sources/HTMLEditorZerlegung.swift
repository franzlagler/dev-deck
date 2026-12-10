import Foundation

/// Tolerant decomposition of HTML for syntax coloring in the editor. Unlike highlight.js, it understands
/// half-finished input: `<h2` without `>`, open attribute values and open comments are recognized immediately.
/// Contents of `<style>` and `<script>` are colored by highlight.js as CSS and JavaScript respectively.
/// Ranges are UTF-16-based (like NSString/NSTextView) and use the highlight.js class names.
public enum HTMLEditorZerlegung {
    public static func bereiche(fuer text: String,
                                hervorhebung: SyntaxHervorhebung = .shared) -> [SyntaxHervorhebung.Bereich] {
        let z = Array(text.utf16)
        var ergebnis: [SyntaxHervorhebung.Bereich] = []
        var i = 0

        func merke(_ start: Int, _ ende: Int, _ klasse: String) {
            if ende > start { ergebnis.append(.init(bereich: NSRange(location: start, length: ende - start), klasse: klasse)) }
        }
        func beginntMit(_ muster: String, bei pos: Int, ohneGrossKlein: Bool = false) -> Bool {
            let m = Array((ohneGrossKlein ? muster.lowercased() : muster).utf16)
            guard pos + m.count <= z.count else { return false }
            for k in 0..<m.count {
                var c = z[pos + k]
                if ohneGrossKlein, c >= 65, c <= 90 { c += 32 }
                if c != m[k] { return false }
            }
            return true
        }
        func finde(_ muster: String, ab pos: Int, ohneGrossKlein: Bool = false) -> Int? {
            var p = pos
            while p < z.count {
                if beginntMit(muster, bei: p, ohneGrossKlein: ohneGrossKlein) { return p }
                p += 1
            }
            return nil
        }
        func istBuchstabe(_ c: UInt16) -> Bool { (c >= 65 && c <= 90) || (c >= 97 && c <= 122) }
        func istNamenszeichen(_ c: UInt16) -> Bool {
            istBuchstabe(c) || (c >= 48 && c <= 57) || c == 45 || c == 58 || c == 95 || c == 46
        }
        func istLeer(_ c: UInt16) -> Bool { c == 32 || c == 9 || c == 10 || c == 13 }
        let kleiner: UInt16 = 60, groesser: UInt16 = 62, schraeg: UInt16 = 47, gleich: UInt16 = 61
        let anf: UInt16 = 34, apo: UInt16 = 39, und: UInt16 = 38, neueZeile: UInt16 = 10

        while i < z.count {
            let c = z[i]

            // Comment, also open until the end.
            if beginntMit("<!--", bei: i) {
                let ende = finde("-->", ab: i + 4).map { $0 + 3 } ?? z.count
                merke(i, ende, "hljs-comment")
                i = ende
                continue
            }
            // Doctype and other declarations.
            if beginntMit("<!", bei: i) {
                var ende = i + 2
                while ende < z.count, z[ende] != groesser, z[ende] != kleiner { ende += 1 }
                if ende < z.count, z[ende] == groesser { ende += 1 }
                merke(i, ende, "hljs-meta")
                i = ende
                continue
            }
            // A lone „<“ (e.g. just typed, before end of line or another tag): color immediately.
            // Only „<“ followed by a space counts as text (a < b).
            if c == kleiner, i + 1 < z.count, !istBuchstabe(z[i + 1]), z[i + 1] != schraeg,
               z[i + 1] != 32, z[i + 1] != 9 {
                merke(i, i + 1, "hljs-tag")
                i += 1
                continue
            }
            // Tag: „<“ followed by a letter, „/“ or the end of the text.
            if c == kleiner, i + 1 >= z.count || istBuchstabe(z[i + 1]) || z[i + 1] == schraeg {
                let start = i
                i += 1
                let schliessend = i < z.count && z[i] == schraeg
                if schliessend { i += 1 }
                merke(start, i, "hljs-tag")

                let nameStart = i
                while i < z.count, istNamenszeichen(z[i]) { i += 1 }
                merke(nameStart, i, "hljs-name")
                let name = String(utf16CodeUnits: Array(z[nameStart..<i]), count: i - nameStart).lowercased()

                var geschlossen = false
                attribute: while i < z.count {
                    let a = z[i]
                    if istLeer(a) { i += 1; continue }
                    if a == groesser { merke(i, i + 1, "hljs-tag"); i += 1; geschlossen = true; break attribute }
                    if a == schraeg, i + 1 < z.count, z[i + 1] == groesser { merke(i, i + 2, "hljs-tag"); i += 2; break attribute }
                    if a == kleiner { break attribute } // a new tag begins, this one was incomplete
                    if a == gleich {
                        i += 1
                        while i < z.count, z[i] == 32 || z[i] == 9 { i += 1 }
                        guard i < z.count else { break attribute }
                        if z[i] == anf || z[i] == apo {
                            let quote = z[i]
                            let wertStart = i
                            i += 1
                            while i < z.count, z[i] != quote, z[i] != neueZeile { i += 1 }
                            let zu = i < z.count && z[i] == quote
                            if zu { i += 1 }
                            merke(wertStart, i, "hljs-string")
                            // Open value at end of line: the tag is unfinished, the next line is different content.
                            if !zu { break attribute }
                        } else {
                            let wertStart = i
                            while i < z.count, !istLeer(z[i]), z[i] != groesser, z[i] != kleiner { i += 1 }
                            merke(wertStart, i, "hljs-string")
                        }
                        continue
                    }
                    let attrStart = i
                    while i < z.count, !istLeer(z[i]), z[i] != gleich, z[i] != groesser, z[i] != kleiner,
                          z[i] != anf, z[i] != apo, !(z[i] == schraeg && i + 1 < z.count && z[i + 1] == groesser) { i += 1 }
                    if i == attrStart { i += 1 } else { merke(attrStart, i, "hljs-attr") }
                }

                // Color the content of <style>/<script> as CSS and JavaScript respectively.
                if geschlossen, !schliessend, name == "style" || name == "script" {
                    let inhaltStart = i
                    let inhaltEnde = finde("</\(name)", ab: i, ohneGrossKlein: true) ?? z.count
                    if inhaltEnde > inhaltStart {
                        let inhalt = String(utf16CodeUnits: Array(z[inhaltStart..<inhaltEnde]), count: inhaltEnde - inhaltStart)
                        let sprache = name == "style" ? "css" : "javascript"
                        for b in hervorhebung.bereiche(fuer: inhalt, sprache: sprache) {
                            merke(inhaltStart + b.bereich.location, inhaltStart + NSMaxRange(b.bereich), b.klasse)
                        }
                    }
                    i = inhaltEnde
                }
                continue
            }
            // Entities such as &lt; &amp; &#8212; &#x2014;
            if c == und {
                var e = i + 1
                if e < z.count, z[e] == 35 { // #
                    e += 1
                    if e < z.count, z[e] == 120 || z[e] == 88 { e += 1 }
                }
                let inhaltStart = e
                while e < z.count, istNamenszeichen(z[e]), e - i < 32 { e += 1 }
                if e > inhaltStart, e < z.count, z[e] == 59 { // ;
                    merke(i, e + 1, "hljs-number")
                    i = e + 1
                    continue
                }
            }
            i += 1
        }
        return ergebnis
    }
}
