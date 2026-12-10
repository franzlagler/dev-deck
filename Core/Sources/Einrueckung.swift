import Foundation

/// Indentation in the HTML editor: two spaces per level, as in the rest of the HTML of the slides.
/// Pure text logic on UTF-16 positions (like `NSTextView`); the editor applies the edit,
/// so that undo and VoiceOver stay those of the system.
public enum Einrueckung {
    public static let einheit = "  "

    /// Replace `bereich` with `ersatz` and then set the selection to `auswahl`.
    public struct Bearbeitung: Equatable, Sendable {
        public var bereich: NSRange
        public var ersatz: String
        public var auswahl: NSRange

        public init(bereich: NSRange, ersatz: String, auswahl: NSRange) {
            self.bereich = bereich
            self.ersatz = ersatz
            self.auswahl = auswahl
        }
    }

    // MARK: Line break

    /// Return only inserts a line break (and replaces the selection). The indentation of the line is not carried over and after an
    /// opening tag there is no level any more: indent with Tab or the „HTML einrücken“ button.
    public static func zeilenumbruch(in text: String, auswahl: NSRange) -> Bearbeitung {
        einfuegen("\n", statt: auswahl)
    }

    // MARK: Tab and Shift-Tab

    /// Tab: without a selection one level at the cursor; with a selection all touched lines are indented
    /// (a selection is never replaced by spaces). `nil` if the selection touches only empty lines.
    public static func einruecken(in text: String, auswahl: NSRange) -> Bearbeitung? {
        guard auswahl.length > 0 else { return einfuegen(einheit, statt: auswahl) }
        return zeilenweise(text, auswahl) { zeile in
            zeile.isEmpty ? (zeile, 0) : (einheit + zeile, -(einheit as NSString).length)
        }
    }

    /// Shift-Tab: the touched lines lose one level (up to two spaces or one tab).
    /// `nil` if no line is indented.
    public static func ausruecken(in text: String, auswahl: NSRange) -> Bearbeitung? {
        zeilenweise(text, auswahl) { zeile in
            let weg = zeile.hasPrefix("\t") ? 1 : zeile.prefix(2).prefix { $0 == " " }.count
            return (String(zeile.dropFirst(weg)), weg)
        }
    }

    // MARK: Input

    /// Typing `/` directly after `<` at the start of a line: the closing tag moves out one level.
    public static func eingabe(_ zeichen: String, in text: String, auswahl: NSRange) -> Bearbeitung? {
        guard zeichen == "/", auswahl.length == 0 else { return nil }
        let s = text as NSString
        let zeile = zeilenanfang(s, auswahl.location)
        let davor = s.substring(with: NSRange(location: zeile, length: auswahl.location - zeile))
        let einzug = davor.dropLast()
        guard davor.hasSuffix("<"), !einzug.isEmpty, einzug.allSatisfy({ $0 == " " || $0 == "\t" }),
              !imCodeBlock(s, auswahl.location) else { return nil }
        let weg = einzug.hasPrefix("\t") ? 1 : min(2, einzug.prefix { $0 == " " }.count)
        let ersatz = String(einzug.dropFirst(weg)) + "</"
        return Bearbeitung(bereich: NSRange(location: zeile, length: auswahl.location - zeile), ersatz: ersatz,
                           auswahl: NSRange(location: zeile + (ersatz as NSString).length, length: 0))
    }

    // MARK: Helpers

    private static func einfuegen(_ ersatz: String, statt auswahl: NSRange) -> Bearbeitung {
        Bearbeitung(bereich: auswahl, ersatz: ersatz,
                    auswahl: NSRange(location: auswahl.location + (ersatz as NSString).length, length: 0))
    }

    private static func zeilenanfang(_ s: NSString, _ ort: Int) -> Int {
        s.lineRange(for: NSRange(location: ort, length: 0)).location
    }

    /// Is the position inside a `<pre>` whose whitespace belongs to the content?
    private static func imCodeBlock(_ s: NSString, _ ort: Int) -> Bool {
        let davor = s.substring(to: ort).lowercased() as NSString
        let auf = davor.range(of: "<pre", options: .backwards).location
        guard auf != NSNotFound else { return false }
        let zu = davor.range(of: "</pre>", options: .backwards).location
        return zu == NSNotFound || zu < auf
    }

    /// Applies `aendere` to every line the selection touches. `aendere` returns the new line and
    /// how many characters at the start of the line are removed (negative: added). A line at whose start the
    /// selection merely ends does not count. `nil` if nothing changes.
    private static func zeilenweise(_ text: String, _ auswahl: NSRange,
                                    _ aendere: (String) -> (String, Int)) -> Bearbeitung? {
        let s = text as NSString
        var ende = NSMaxRange(auswahl)
        if auswahl.length > 0, zeilenanfang(s, ende) == ende { ende -= 1 }
        let block = s.lineRange(for: NSRange(location: auswahl.location, length: ende - auswahl.location))
        let blockText = s.substring(with: block)

        var zeilen = blockText.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if blockText.hasSuffix("\n") { zeilen.removeLast() }

        // For each line: start in the old text and change at the line start.
        var aenderungen: [(anfang: Int, weg: Int)] = []
        var neueZeilen: [String] = []
        var ort = block.location
        for zeile in zeilen {
            let (neu, weg) = aendere(zeile)
            aenderungen.append((ort, weg))
            neueZeilen.append(neu)
            ort += (zeile as NSString).length + 1
        }
        guard aenderungen.contains(where: { $0.weg != 0 }) else { return nil }

        /// New position of an old one: lines that begin before it shift it; if it falls into the
        /// removed indentation of its line, it moves to the line start.
        func neuePosition(_ p: Int) -> Int {
            var verschiebung = 0
            for a in aenderungen where a.anfang < p {
                verschiebung -= a.weg > 0 ? min(a.weg, p - a.anfang) : a.weg
            }
            return p + verschiebung
        }
        let anfang = neuePosition(auswahl.location)
        let schluss = neuePosition(NSMaxRange(auswahl))
        let ersatz = neueZeilen.joined(separator: "\n") + (blockText.hasSuffix("\n") ? "\n" : "")
        return Bearbeitung(bereich: block, ersatz: ersatz, auswahl: NSRange(location: anfang, length: schluss - anfang))
    }
}
