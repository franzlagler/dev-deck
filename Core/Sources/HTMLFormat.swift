import Foundation

/// Indents HTML according to its nesting – nothing more (ADR 0036): lines are neither wrapped nor joined,
/// nothing is added or repaired. Only the whitespace at the line start changes, two spaces per level.
/// In `<pre>`, `<style>`, `<script>`, `<textarea>`, in comments and in tags spanning several lines everything stays as it is.
public enum HTMLFormat {
    private static let leere: Set<String> = ["area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta",
                                             "source", "track", "wbr"]
    private static let roh: Set<String> = ["pre", "style", "script", "textarea"]

    private struct Zustand {
        var stapel: [String] = []
        var rohElement: String?
        var imKommentar = false
        /// A tag that began in an earlier line and is not yet closed.
        var offenesTag: (name: String, schliessend: Bool, anfangsAnfuehrung: Character?)?
    }

    public static func einruecken(_ html: String) -> String {
        var z = Zustand()
        var ergebnis: [String] = []
        for zeile in html.split(separator: "\n", omittingEmptySubsequences: false) {
            var zeichen = Array(zeile)
            // Lines in the middle of a comment, tag or raw text remain unchanged.
            let unveraenderlich = z.imKommentar || z.offenesTag != nil
                || (z.rohElement != nil && !beginntMitSchliessendemTag(zeichen, name: z.rohElement!))
            if unveraenderlich {
                scanne(zeichen, ab: 0, &z)
                ergebnis.append(String(zeile))
                continue
            }
            z.rohElement = nil
            let beginn = zeichen.firstIndex { $0 != " " && $0 != "\t" } ?? zeichen.count
            zeichen = Array(zeichen[beginn...])
            if zeichen.isEmpty { ergebnis.append(""); continue }
            let weiter = fuehrendeTags(zeichen, &z)
            ergebnis.append(String(repeating: "  ", count: z.stapel.count) + String(zeichen))
            scanne(zeichen, ab: weiter, &z)
        }
        return ergebnis.joined(separator: "\n")
    }

    private static func beginntMitSchliessendemTag(_ zeichen: [Character], name: String) -> Bool {
        let text = String(zeichen.drop { $0 == " " || $0 == "\t" }).lowercased()
        return text.hasPrefix("</\(name)")
    }

    /// Closing tags at the line start (and a `<li>` after an open `<li>`) already affect the indentation of the line.
    /// Returns the position after the processed closing tags.
    private static func fuehrendeTags(_ zeichen: [Character], _ z: inout Zustand) -> Int {
        var i = 0
        while let tag = tag(in: zeichen, bei: i), tag.schliessend {
            schliesse(tag.name, &z.stapel)
            i = tag.ende
        }
        if let tag = tag(in: zeichen, bei: i), !tag.schliessend { schliesseAutomatisch(vor: tag.name, &z.stapel) }
        return i
    }

    private struct Tag { let name: String; let schliessend: Bool; let ende: Int }

    /// A complete tag that begins at position `i` and ends in this line.
    private static func tag(in zeichen: [Character], bei i: Int) -> Tag? {
        guard i < zeichen.count, zeichen[i] == "<" else { return nil }
        var j = i + 1
        let schliessend = j < zeichen.count && zeichen[j] == "/"
        if schliessend { j += 1 }
        let anfang = j
        while j < zeichen.count, zeichen[j].isLetter || zeichen[j].isNumber || zeichen[j] == "-" || zeichen[j] == ":" { j += 1 }
        guard j > anfang, zeichen[anfang].isLetter else { return nil }
        let name = String(zeichen[anfang..<j]).lowercased()
        guard let ende = tagEnde(zeichen, ab: j, anfuehrung: nil) else { return nil }
        return Tag(name: name, schliessend: schliessend, ende: ende.position + 1)
    }

    /// Position of `>` that ends the tag (respecting quotes); `nil` if the line ends before.
    private static func tagEnde(_ zeichen: [Character], ab i: Int, anfuehrung: Character?) -> (position: Int, selbstschliessend: Bool)? {
        var anfuehrung = anfuehrung
        var j = i
        while j < zeichen.count {
            let c = zeichen[j]
            if let a = anfuehrung { if c == a { anfuehrung = nil } }
            else if c == "\"" || c == "'" { anfuehrung = c }
            else if c == ">" { return (j, j > 0 && zeichen[j - 1] == "/") }
            j += 1
        }
        return nil
    }

    private static func schliesse(_ name: String, _ stapel: inout [String]) {
        guard let index = stapel.lastIndex(of: name) else { return }
        stapel.removeSubrange(index...)
    }

    /// `<li>` closes an open `<li>` etc., even without a closing tag.
    private static func schliesseAutomatisch(vor name: String, _ stapel: inout [String]) {
        let gruppen: [String: Set<String>] = ["li": ["li"], "dt": ["dt", "dd"], "dd": ["dt", "dd"],
                                              "td": ["td", "th"], "th": ["td", "th"], "tr": ["td", "th", "tr"], "option": ["option"]]
        guard let zu = gruppen[name] else { return }
        while let letztes = stapel.last, zu.contains(letztes) { stapel.removeLast() }
    }

    /// Reads a line from `ab` and updates stack, comment, raw and tag state.
    private static func scanne(_ zeichen: [Character], ab start: Int, _ z: inout Zustand) {
        var i = start
        // Finish reading a tag from an earlier line.
        if let offen = z.offenesTag {
            guard let ende = tagEnde(zeichen, ab: 0, anfuehrung: offen.anfangsAnfuehrung) else { return }
            z.offenesTag = nil
            wende(Tag(name: offen.name, schliessend: offen.schliessend, ende: ende.position + 1),
                  selbstschliessend: ende.selbstschliessend, &z)
            i = ende.position + 1
        }
        while i < zeichen.count {
            if z.imKommentar {
                guard let ende = finde("-->", in: zeichen, ab: i) else { return }
                z.imKommentar = false
                i = ende + 3
                continue
            }
            if let roh = z.rohElement {
                guard let ende = finde("</\(roh)", in: zeichen, ab: i) else { return }
                i = ende
                z.rohElement = nil
            }
            guard let lt = zeichen[i...].firstIndex(of: "<") else { return }
            i = lt
            if finde("<!--", in: zeichen, ab: i) == i { z.imKommentar = true; i += 4; continue }
            if i + 1 < zeichen.count, zeichen[i + 1] == "!" || zeichen[i + 1] == "?" {
                guard let ende = tagEnde(zeichen, ab: i + 1, anfuehrung: nil) else { return }
                i = ende.position + 1
                continue
            }
            var j = i + 1
            let schliessend = j < zeichen.count && zeichen[j] == "/"
            if schliessend { j += 1 }
            let anfang = j
            while j < zeichen.count, zeichen[j].isLetter || zeichen[j].isNumber || zeichen[j] == "-" || zeichen[j] == ":" { j += 1 }
            guard j > anfang, zeichen[anfang].isLetter else { i += 1; continue }
            let name = String(zeichen[anfang..<j]).lowercased()
            if let ende = tagEnde(zeichen, ab: j, anfuehrung: nil) {
                wende(Tag(name: name, schliessend: schliessend, ende: ende.position + 1), selbstschliessend: ende.selbstschliessend, &z)
                i = ende.position + 1
            } else {
                z.offenesTag = (name, schliessend, offeneAnfuehrung(zeichen, ab: j))
                return
            }
        }
    }

    /// The quote that is still open at the line end.
    private static func offeneAnfuehrung(_ zeichen: [Character], ab i: Int) -> Character? {
        var a: Character?
        for c in zeichen[i...] { if let x = a { if c == x { a = nil } } else if c == "\"" || c == "'" { a = c } }
        return a
    }

    private static func wende(_ tag: Tag, selbstschliessend: Bool, _ z: inout Zustand) {
        if tag.schliessend { schliesse(tag.name, &z.stapel); return }
        if leere.contains(tag.name) || selbstschliessend { return }
        schliesseAutomatisch(vor: tag.name, &z.stapel)
        z.stapel.append(tag.name)
        if roh.contains(tag.name) { z.rohElement = tag.name }
    }

    private static func finde(_ muster: String, in zeichen: [Character], ab i: Int) -> Int? {
        let m = Array(muster.lowercased())
        guard !m.isEmpty, zeichen.count >= m.count else { return nil }
        var j = i
        while j + m.count <= zeichen.count {
            if (0..<m.count).allSatisfy({ Character(String(zeichen[j + $0]).lowercased()) == m[$0] }) { return j }
            j += 1
        }
        return nil
    }
}
