import AppKit
import DevDeckCore

/// Umrechnung zwischen den Zeilen der Notizen (Fachlogik, gespeichert als Markdown) und formatiertem Text
/// für das Keynote-artige Notizfeld: Fett und Kursiv als Schrift, Listen als echte Textlisten (TextKit 1,
/// Marke als „\t•\t“ im Text wie in TextEdit). Regieanweisungen bleiben gewöhnlicher Text.
enum NotizenRichText {
    typealias Zeile = NotizenMarkdown.Zeile
    typealias Lauf = NotizenMarkdown.Lauf

    static let groesse = NSFont.systemFontSize + 1
    static var grund: NSFont { .systemFont(ofSize: groesse) }

    static func schrift(fett: Bool, kursiv: Bool) -> NSFont {
        let basis = NSFont.systemFont(ofSize: groesse, weight: fett ? .bold : .regular)
        return kursiv ? NSFontManager.shared.convert(basis, toHaveTrait: .italicFontMask) : basis
    }

    /// Wie im Markdown: „-“ für Aufzählungen auf jeder Ebene, „1.“ für nummerierte Listen.
    static let strich = NSTextList.MarkerFormat(rawValue: "-")
    static let nummer = NSTextList.MarkerFormat(rawValue: "{decimal}.")

    static func markenformat(_ punkt: NotizenMarkdown.Listenpunkt) -> NSTextList.MarkerFormat {
        punkt.nummeriert ? nummer : strich
    }

    /// Absatzstil eines Listenpunkts: Marke und Text eingerückt je Ebene.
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

    // MARK: Zeilen → Text

    static func attributiert(_ zeilen: [Zeile]) -> NSAttributedString {
        let ergebnis = NSMutableAttributedString()
        var listen: [NSTextList] = []
        var nummern: [Int] = []
        for (index, zeile) in zeilen.enumerated() {
            var marke = ""
            if let punkt = zeile.liste {
                // Zusammenhängende Punkte teilen sich ihre Listen – sonst zählt die Nummerierung neu.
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

    // MARK: Text → Zeilen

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
        // Ein abschließender Umbruch zählt nicht: Die Textansicht hängt beim Fortsetzen einer Liste am Ende selbst einen an.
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
            // Die Marke „\t…\t“ steht im Text; sie gehört nicht zum Inhalt.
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

    /// Markdown → formatierter Text und zurück, für Vergleiche beim Aktualisieren.
    static func text(aus markdown: String) -> NSAttributedString { attributiert(NotizenMarkdown.zeilen(aus: markdown)) }
    static func markdown(aus text: NSAttributedString) -> String { NotizenMarkdown.markdown(aus: zeilen(aus: text)) }

    /// Gleicher Inhalt? Abschließende Umbrüche zählen nicht.
    static func gleich(_ text: NSAttributedString, _ markdown: String) -> Bool {
        func ohneEnde(_ s: String) -> Substring { s.reversed().drop { $0 == "\n" }.reversed().map(String.init).joined()[...] }
        return ohneEnde(self.markdown(aus: text)) == ohneEnde(markdown)
    }
}
