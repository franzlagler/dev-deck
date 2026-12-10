import Foundation

/// Markdown der Speaker Notes: Hervorhebungen, Regieanweisungen und die Umrechnung in formatierte Zeilen.
/// Code gibt es in Notizen nicht – Backticks bleiben gewöhnliche Zeichen.
/// Dieselben Regeln wie `NotizenHTML` – was hier fett erscheint, wird in Presenter-Ansicht und Export `<strong>`.
/// Positionen in UTF-16 wie `NSTextView`.
public enum NotizenMarkdown {
    public enum Art: String, Sendable { case fett, kursiv, zeichen, regie }

    public struct Hervorhebung: Equatable, Sendable {
        public let art: Art
        public let bereich: NSRange
    }

    // MARK: Hervorhebung

    public static func hervorhebungen(in text: String) -> [Hervorhebung] {
        // Gefundenes wird in einer Kopie maskiert, damit z. B. Sterne im Code oder im Fett nicht noch einmal zählen.
        let maske = NSMutableString(string: text)
        var ergebnis: [Hervorhebung] = []

        func maskiere(_ r: NSRange) {
            maske.replaceCharacters(in: r, with: String(repeating: "\u{1}", count: r.length))
        }

        // Listenzeichen am Zeilenanfang.
        for treffer in finde(#"(?m)^[ \t]*((?:[-*]|\d+\.) )"#, in: maske as String) {
            let r = treffer.range(at: 1)
            ergebnis.append(.init(art: .zeichen, bereich: r))
            maskiere(r)
        }
        // Regieanweisungen wie [Pause]; ein Markdown-Link [Text](Adresse) gehört nicht dazu.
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

    /// Regieanweisungen der Notizen, z. B. für die Presenter-Ansicht.
    public static func regieanweisungen(in text: String) -> [Regieanweisung] {
        hervorhebungen(in: text).filter { $0.art == .regie }
            .map { Regieanweisung(text: (text as NSString).substring(with: $0.bereich), bereich: $0.bereich) }
    }

    private static func finde(_ muster: String, in text: String) -> [NSTextCheckingResult] {
        guard let regex = try? NSRegularExpression(pattern: muster) else { return [] }
        return regex.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    }

    // MARK: Zeilen mit Läufen (Keynote-artiges Notizfeld)

    /// Listenpunkt einer Zeile: Ebene (zwei Leerzeichen je Ebene im Markdown) und ob nummeriert.
    public struct Listenpunkt: Equatable, Sendable {
        public var ebene: Int
        public var nummeriert: Bool
        public init(ebene: Int, nummeriert: Bool) {
            self.ebene = ebene
            self.nummeriert = nummeriert
        }
    }

    /// Ein Stück Text mit einheitlicher Formatierung.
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

    /// Eine Zeile der Notizen: optional ein Listenpunkt, dann formatierte Läufe. Regieanweisungen bleiben Text.
    public struct Zeile: Equatable, Sendable {
        public var liste: Listenpunkt?
        public var laeufe: [Lauf]
        public init(liste: Listenpunkt?, laeufe: [Lauf]) {
            self.liste = liste
            self.laeufe = laeufe
        }
    }

    /// Markdown → Zeilen, nach denselben Regeln wie `NotizenHTML`.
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

    /// Zeilen → Markdown. Nummern werden fortlaufend neu gezählt, gleiche benachbarte Läufe verschmelzen.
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
