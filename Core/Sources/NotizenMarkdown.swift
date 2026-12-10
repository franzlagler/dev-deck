import Foundation

/// Markdown of the speaker notes: emphasis, stage directions and the conversion into formatted lines.
/// There is no code in notes – backticks remain ordinary characters.
/// Same rules as `NotizenHTML` – what appears bold here becomes `<strong>` in presenter view and export.
/// Positions in UTF-16 like `NSTextView`.
public enum NotizenMarkdown {
    public enum Art: String, Sendable { case fett, kursiv, zeichen, regie }

    public struct Hervorhebung: Equatable, Sendable {
        public let art: Art
        public let bereich: NSRange
    }

    // MARK: Emphasis

    public static func hervorhebungen(in text: String) -> [Hervorhebung] {
        // Found items are masked in a copy so that e.g. asterisks in code or in bold do not count again.
        let maske = NSMutableString(string: text)
        var ergebnis: [Hervorhebung] = []

        func maskiere(_ r: NSRange) {
            maske.replaceCharacters(in: r, with: String(repeating: "\u{1}", count: r.length))
        }

        // List markers at the line start.
        for treffer in finde(#"(?m)^[ \t]*((?:[-*]|\d+\.) )"#, in: maske as String) {
            let r = treffer.range(at: 1)
            ergebnis.append(.init(art: .zeichen, bereich: r))
            maskiere(r)
        }
        // Stage directions like [Pause]; a Markdown link [Text](Adresse) does not belong to them.
        for treffer in finde(Self.regieMuster, in: maske as String) {
            ergebnis.append(.init(art: .regie, bereich: treffer.range))
            maskiere(treffer.range)
        }
        betone(#"\*\*([^*\n]+)\*\*"#, .fett, 2)
        betone(#"\*([^*\n]+)\*"#, .kursiv, 1)
        return ergebnis.sorted { $0.bereich.location < $1.bereich.location }

        func betone(_ muster: String, _ art: Art, _ zeichenLaenge: Int) {
            for treffer in finde(muster, in: maske as String) {
                let ganz = treffer.range, innen = treffer.range(at: 1)
                ergebnis.append(.init(art: .zeichen, bereich: NSRange(location: ganz.location, length: zeichenLaenge)))
                ergebnis.append(.init(art: art, bereich: innen))
                ergebnis.append(.init(art: .zeichen, bereich: NSRange(location: NSMaxRange(innen), length: zeichenLaenge)))
                maskiere(ganz)
            }
        }
    }

    static let regieMuster = #"\[[^\[\]\n]{1,30}\](?!\()"#

    public struct Regieanweisung: Equatable, Sendable {
        public let text: String
        public let bereich: NSRange
    }

    /// Stage directions of the notes, e.g. for the presenter view.
    public static func regieanweisungen(in text: String) -> [Regieanweisung] {
        hervorhebungen(in: text).filter { $0.art == .regie }
            .map { Regieanweisung(text: (text as NSString).substring(with: $0.bereich), bereich: $0.bereich) }
    }

    private static func finde(_ muster: String, in text: String) -> [NSTextCheckingResult] {
        guard let regex = try? NSRegularExpression(pattern: muster) else { return [] }
        return regex.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    }

    // MARK: Lines with runs (Keynote-style notes field)

    /// List item of a line: level (two spaces per level in Markdown) and whether numbered.
    public struct Listenpunkt: Equatable, Sendable {
        public var ebene: Int
        public var nummeriert: Bool
        public init(ebene: Int, nummeriert: Bool) {
            self.ebene = ebene
            self.nummeriert = nummeriert
        }
    }

    /// A piece of text with uniform formatting.
    public struct Lauf: Equatable, Sendable {
        public var text: String
        public var fett: Bool
        public var kursiv: Bool
        public init(text: String, fett: Bool = false, kursiv: Bool = false) {
            self.text = text
            self.fett = fett
            self.kursiv = kursiv
        }
    }

    /// A line of the notes: optionally a list item, then formatted runs. Stage directions remain text.
    public struct Zeile: Equatable, Sendable {
        public var liste: Listenpunkt?
        public var laeufe: [Lauf]
        public init(liste: Listenpunkt?, laeufe: [Lauf]) {
            self.liste = liste
            self.laeufe = laeufe
        }
    }

    /// Markdown → lines, by the same rules as `NotizenHTML`.
    public static func zeilen(aus markdown: String) -> [Zeile] {
        markdown.components(separatedBy: "\n").map { zeile in
            guard let t = zeile.firstMatch(of: #/^( *)(?:[-*]|(\d+)\.) /#) else {
                return Zeile(liste: nil, laeufe: laeufe(aus: zeile))
            }
            return Zeile(liste: Listenpunkt(ebene: t.1.count / 2, nummeriert: t.2 != nil),
                         laeufe: laeufe(aus: String(zeile[t.range.upperBound...])))
        }
    }

    private static func laeufe(aus text: String) -> [Lauf] {
        var ergebnis: [Lauf] = []
        var rest = Substring(text)
        func plain(_ s: Substring) { if !s.isEmpty { ergebnis.append(Lauf(text: String(s))) } }
        while let t = rest.firstMatch(of: /\*\*\*([^*\n]+)\*\*\*|\*\*([^*\n]+)\*\*|\*([^*\n]+)\*/) {
            plain(rest[rest.startIndex..<t.range.lowerBound])
            if let beides = t.1 { ergebnis.append(Lauf(text: String(beides), fett: true, kursiv: true)) }
            else if let fett = t.2 { ergebnis.append(Lauf(text: String(fett), fett: true)) }
            else if let kursiv = t.3 { ergebnis.append(Lauf(text: String(kursiv), kursiv: true)) }
            rest = rest[t.range.upperBound...]
        }
        plain(rest)
        return ergebnis
    }

    /// Lines → Markdown. Numbers are renumbered consecutively, equal adjacent runs merge.
    public static func markdown(aus zeilen: [Zeile]) -> String {
        var zaehler: [Int: Int] = [:]
        return zeilen.map { zeile -> String in
            var anfang = ""
            if let punkt = zeile.liste {
                zaehler = zaehler.filter { $0.key <= punkt.ebene }
                let einzug = String(repeating: " ", count: 2 * punkt.ebene)
                if punkt.nummeriert {
                    zaehler[punkt.ebene, default: 0] += 1
                    anfang = einzug + "\(zaehler[punkt.ebene]!). "
                } else {
                    zaehler[punkt.ebene] = nil
                    anfang = einzug + "- "
                }
            } else {
                zaehler = [:]
            }
            return anfang + verschmolzen(zeile.laeufe).map { lauf in
                let zeichen = lauf.fett && lauf.kursiv ? "***" : lauf.fett ? "**" : lauf.kursiv ? "*" : ""
                return zeichen + lauf.text + zeichen
            }.joined()
        }.joined(separator: "\n")
    }

    private static func verschmolzen(_ laeufe: [Lauf]) -> [Lauf] {
        var ergebnis: [Lauf] = []
        for lauf in laeufe where !lauf.text.isEmpty {
            if var letzter = ergebnis.last, letzter.fett == lauf.fett, letzter.kursiv == lauf.kursiv {
                letzter.text += lauf.text
                ergebnis[ergebnis.count - 1] = letzter
            } else {
                ergebnis.append(lauf)
            }
        }
        return ergebnis
    }
}
