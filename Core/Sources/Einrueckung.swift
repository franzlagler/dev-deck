import Foundation

/// Einrückung im HTML-Editor: zwei Leerzeichen je Ebene, wie im übrigen HTML der Slides.
/// Reine Textlogik auf UTF-16-Positionen (wie `NSTextView`); der Editor wendet die Bearbeitung an,
/// damit Undo und VoiceOver die des Systems bleiben.
public enum Einrueckung {
    public static let einheit = "  "

    /// Ersetze `bereich` durch `ersatz` und setze danach die Auswahl auf `auswahl`.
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

    // MARK: Zeilenumbruch

    /// Return setzt nur einen Zeilenumbruch (und ersetzt die Auswahl). Die Einrückung der Zeile wird nicht übernommen und nach einem
    /// öffnenden Tag gibt es keine Ebene mehr: Eingerückt wird mit Tab oder dem Knopf „HTML einrücken“.
    public static func zeilenumbruch(in text: String, auswahl: NSRange) -> Bearbeitung {
        einfuegen("\n", statt: auswahl)
    }

    // MARK: Tab und Umschalt-Tab

    /// Tab: ohne Auswahl eine Ebene an der Cursorstelle; mit Auswahl rücken alle berührten Zeilen ein
    /// (eine Auswahl wird nie durch Leerzeichen ersetzt). `nil`, wenn die Auswahl nur leere Zeilen berührt.
    public static func einruecken(in text: String, auswahl: NSRange) -> Bearbeitung? {
        guard auswahl.length > 0 else { return einfuegen(einheit, statt: auswahl) }
        return zeilenweise(text, auswahl) { zeile in
            zeile.isEmpty ? (zeile, 0) : (einheit + zeile, -(einheit as NSString).length)
        }
    }

    /// Umschalt-Tab: Die berührten Zeilen verlieren eine Ebene (bis zu zwei Leerzeichen oder einen Tabulator).
    /// `nil`, wenn keine Zeile eingerückt ist.
    public static func ausruecken(in text: String, auswahl: NSRange) -> Bearbeitung? {
        zeilenweise(text, auswahl) { zeile in
            let weg = zeile.hasPrefix("\t") ? 1 : zeile.prefix(2).prefix { $0 == " " }.count
            return (String(zeile.dropFirst(weg)), weg)
        }
    }

    // MARK: Eingabe

    /// Tippen von `/` direkt nach `<` am Zeilenanfang: Das schließende Tag rückt eine Ebene aus.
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

    // MARK: Hilfen

    private static func einfuegen(_ ersatz: String, statt auswahl: NSRange) -> Bearbeitung {
        Bearbeitung(bereich: auswahl, ersatz: ersatz,
                    auswahl: NSRange(location: auswahl.location + (ersatz as NSString).length, length: 0))
    }

    private static func zeilenanfang(_ s: NSString, _ ort: Int) -> Int {
        s.lineRange(for: NSRange(location: ort, length: 0)).location
    }

    /// Liegt die Stelle in einem `<pre>`, dessen Leerraum zum Inhalt gehört?
    private static func imCodeBlock(_ s: NSString, _ ort: Int) -> Bool {
        let davor = s.substring(to: ort).lowercased() as NSString
        let auf = davor.range(of: "<pre", options: .backwards).location
        guard auf != NSNotFound else { return false }
        let zu = davor.range(of: "</pre>", options: .backwards).location
        return zu == NSNotFound || zu < auf
    }

    /// Wendet `aendere` auf jede Zeile an, die die Auswahl berührt. `aendere` liefert die neue Zeile und
    /// wie viele Zeichen am Zeilenanfang wegfallen (negativ: hinzukommen). Eine Zeile, an deren Anfang die
    /// Auswahl nur endet, zählt nicht. `nil`, wenn sich nichts ändert.
    private static func zeilenweise(_ text: String, _ auswahl: NSRange,
                                    _ aendere: (String) -> (String, Int)) -> Bearbeitung? {
        let s = text as NSString
        var ende = NSMaxRange(auswahl)
        if auswahl.length > 0, zeilenanfang(s, ende) == ende { ende -= 1 }
        let block = s.lineRange(for: NSRange(location: auswahl.location, length: ende - auswahl.location))
        let blockText = s.substring(with: block)

        var zeilen = blockText.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if blockText.hasSuffix("\n") { zeilen.removeLast() }

        // Für jede Zeile: Anfang im alten Text und Änderung am Zeilenanfang.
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

        /// Neue Position einer alten: Zeilen, die vor ihr beginnen, verschieben sie; fällt sie in den
        /// entfernten Einzug ihrer Zeile, rückt sie an den Zeilenanfang.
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
