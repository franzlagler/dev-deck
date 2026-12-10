import AppKit
import DevDeckCore

/// Conversion between the lines of the notes (domain logic, stored as Markdown) and formatted text
/// for the Keynote-like notes field: bold and italic as font, lists as real text lists (TextKit 1,
/// marker as "\t•\t" in the text as in TextEdit). Stage directions remain ordinary text.
enum NotizenRichText {
    typealias Zeile = NotizenMarkdown.Zeile
    typealias Lauf = NotizenMarkdown.Lauf

    static let groesse = NSFont.systemFontSize + 1
    static var grund: NSFont { .systemFont(ofSize: groesse) }

    static func schrift(fett: Bool, kursiv: Bool) -> NSFont {
        let basis = NSFont.systemFont(ofSize: groesse, weight: fett ? .bold : .regular)
        return kursiv ? NSFontManager.shared.convert(basis, toHaveTrait: .italicFontMask) : basis
    }

    /// As in Markdown: "-" for bullet lists on every level, "1." for numbered lists.
    static let strich = NSTextList.MarkerFormat(rawValue: "-")
    static let nummer = NSTextList.MarkerFormat(rawValue: "{decimal}.")

    static func markenformat(_ punkt: NotizenMarkdown.Listenpunkt) -> NSTextList.MarkerFormat {
        punkt.nummeriert ? nummer : strich
    }

    /// Paragraph style of a list item: marker and text indented per level.
    static func stil(listen: [NSTextList]) -> NSParagraphStyle {
        let stil = NSMutableParagraphStyle()
        stil.paragraphSpacing = 2
        guard !listen.isEmpty else { return stil }
        let ebene = CGFloat(listen.count - 1)
        stil.textLists = listen
        stil.tabStops = [NSTextTab(textAlignment: .natural, location: 6 + 20 * ebene),
                         NSTextTab(textAlignment: .natural, location: 24 + 20 * ebene)]
        stil.headIndent = 24 + 20 * ebene
        stil.defaultTabInterval = 20
        return stil
    }

    // MARK: Lines → text

    static func attributiert(_ zeilen: [Zeile]) -> NSAttributedString {
        let ergebnis = NSMutableAttributedString()
        var listen: [NSTextList] = []
        var nummern: [Int] = []
        for (index, zeile) in zeilen.enumerated() {
            var marke = ""
            if let punkt = zeile.liste {
                // Contiguous items share their lists – otherwise the numbering restarts.
                if listen.count > punkt.ebene + 1 {
                    listen.removeLast(listen.count - punkt.ebene - 1)
                    nummern.removeLast(nummern.count - punkt.ebene - 1)
                }
                while listen.count < punkt.ebene + 1 {
                    listen.append(NSTextList(markerFormat: markenformat(.init(ebene: listen.count, nummeriert: punkt.nummeriert)), options: 0))
                    nummern.append(0)
                }
                if listen[punkt.ebene].markerFormat != markenformat(punkt) {
                    listen[punkt.ebene] = NSTextList(markerFormat: markenformat(punkt), options: 0)
                    nummern[punkt.ebene] = 0
                }
                nummern[punkt.ebene] += 1
                marke = "\t\(listen[punkt.ebene].marker(forItemNumber: nummern[punkt.ebene]))\t"
            } else {
                listen = []
                nummern = []
            }
            let stil = stil(listen: zeile.liste == nil ? [] : listen)
            let grundattribute: [NSAttributedString.Key: Any] = [.font: grund, .paragraphStyle: stil, .foregroundColor: NSColor.textColor]
            ergebnis.append(NSAttributedString(string: marke, attributes: grundattribute))
            for lauf in zeile.laeufe {
                var attribute = grundattribute
                attribute[.font] = schrift(fett: lauf.fett, kursiv: lauf.kursiv)
                ergebnis.append(NSAttributedString(string: lauf.text, attributes: attribute))
            }
            if index < zeilen.count - 1 {
                ergebnis.append(NSAttributedString(string: "\n", attributes: grundattribute))
            }
        }
        return ergebnis
    }

    // MARK: Text → lines

    static func zeilen(aus text: NSAttributedString) -> [Zeile] {
        let s = text.string as NSString
        guard s.length > 0 else { return [Zeile(liste: nil, laeufe: [])] }
        var ergebnis: [Zeile] = []
        var ort = 0
        while ort < s.length {
            let absatz = s.paragraphRange(for: NSRange(location: ort, length: 0))
            var inhalt = absatz
            if inhalt.length > 0, s.character(at: NSMaxRange(inhalt) - 1) == 10 { inhalt.length -= 1 }
            ergebnis.append(zeile(text, inhalt))
            ort = NSMaxRange(absatz)
        }
        // A trailing line break does not count: The text view appends one itself at the end when continuing a list.
        return ergebnis
    }

    private static func zeile(_ text: NSAttributedString, _ bereich: NSRange) -> Zeile {
        let s = text.string as NSString
        var inhalt = bereich
        var liste: NotizenMarkdown.Listenpunkt?
        let stilOrt = min(bereich.location, max(0, s.length - 1))
        if let stil = text.attribute(.paragraphStyle, at: stilOrt, effectiveRange: nil) as? NSParagraphStyle,
           let letzte = stil.textLists.last {
            liste = .init(ebene: stil.textLists.count - 1, nummeriert: letzte.isOrdered)
            // The marker "\t…\t" is in the text; it is not part of the content.
            let zeilentext = s.substring(with: bereich)
            if let marke = zeilentext.firstMatch(of: /^\t[^\t\n]*\t/) {
                let laenge = (String(marke.0) as NSString).length
                inhalt = NSRange(location: bereich.location + laenge, length: bereich.length - laenge)
            }
        }
        var laeufe: [Lauf] = []
        if inhalt.length > 0 {
            text.enumerateAttribute(.font, in: inhalt) { wert, teil, _ in
                let schrift = wert as? NSFont ?? grund
                let merkmale = NSFontManager.shared.traits(of: schrift)
                laeufe.append(Lauf(text: s.substring(with: teil), fett: merkmale.contains(.boldFontMask),
                                   kursiv: merkmale.contains(.italicFontMask)))
            }
        }
        return Zeile(liste: liste, laeufe: laeufe)
    }

    /// Markdown → formatted text and back, for comparisons when updating.
    static func text(aus markdown: String) -> NSAttributedString { attributiert(NotizenMarkdown.zeilen(aus: markdown)) }
    static func markdown(aus text: NSAttributedString) -> String { NotizenMarkdown.markdown(aus: zeilen(aus: text)) }

    /// Same content? Trailing line breaks do not count.
    static func gleich(_ text: NSAttributedString, _ markdown: String) -> Bool {
        func ohneEnde(_ s: String) -> Substring { s.reversed().drop { $0 == "\n" }.reversed().map(String.init).joined()[...] }
        return ohneEnde(self.markdown(aus: text)) == ohneEnde(markdown)
    }
}
