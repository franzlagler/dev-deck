import Foundation

/// Schritte der Code-Hervorhebung: `data-steps="2 | 3-5 | 7, 9"` an einem `<code>`.
/// `|` trennt Schritte, `-` bezeichnet Bereiche, `,` mehrere Zeilen in einem Schritt. Zeilen zählen ab 1.
public enum CodeSchritte {
    public struct Fehler: Error, Equatable {
        public let meldung: String
    }

    /// Ein Schritt einer Slide: welcher Code-Block (Index unter allen `<code>` der Slide) und welche Zeilen.
    public struct Schritt: Equatable, Sendable {
        public let block: Int
        public let zeilen: [Int]
    }

    // MARK: Angabe lesen und schreiben

    public static func lies(_ angabe: String) throws -> [[Int]] {
        let bereinigt = angabe.trimmingCharacters(in: .whitespaces)
        guard !bereinigt.isEmpty else { return [] }
        return try bereinigt.split(separator: "|", omittingEmptySubsequences: false).map { teil in
            let teil = teil.trimmingCharacters(in: .whitespaces)
            guard !teil.isEmpty else { throw Fehler(meldung: L("Leerer Schritt in „\(angabe)“.")) }
            var zeilen = Set<Int>()
            for stueck in teil.split(separator: ",") {
                let stueck = stueck.trimmingCharacters(in: .whitespaces)
                let grenzen = stueck.split(separator: "-").map { Int($0.trimmingCharacters(in: .whitespaces)) }
                switch grenzen.count {
                case 1:
                    guard let z = grenzen[0], z >= 1 else { throw Fehler(meldung: L("„\(stueck)“ ist keine Zeilennummer.")) }
                    zeilen.insert(z)
                case 2:
                    guard let von = grenzen[0], let bis = grenzen[1], von >= 1, von <= bis else {
                        throw Fehler(meldung: L("„\(stueck)“ ist kein gültiger Zeilenbereich."))
                    }
                    zeilen.formUnion(von...bis)
                default:
                    throw Fehler(meldung: L("„\(stueck)“ ist keine gültige Angabe."))
                }
            }
            return zeilen.sorted()
        }
    }

    public static func angabe(_ schritte: [[Int]]) -> String {
        schritte.map { gruppen($0).map { $0.count == 1 ? "\($0[0])" : "\($0.first!)-\($0.last!)" }.joined(separator: ", ") }
            .joined(separator: " | ")
    }

    /// Text für Screenreader, z. B. „Zeilen 3 bis 5“.
    public static func beschreibung(_ zeilen: [Int], sprache: String = "de") -> String {
        Decktexte(sprache: sprache).zeilen(gruppen(zeilen), anzahl: zeilen.count)
    }

    /// Fasst aufeinanderfolgende Zeilen zusammen: [1,2,3,5] → [[1,2,3],[5]].
    static func gruppen(_ zeilen: [Int]) -> [[Int]] {
        var ergebnis: [[Int]] = []
        for z in zeilen.sorted() {
            if let letzte = ergebnis.last?.last, z == letzte + 1 { ergebnis[ergebnis.count - 1].append(z) }
            else { ergebnis.append([z]) }
        }
        return ergebnis
    }

    // MARK: Schritte einer Slide

    /// Alle Schritte einer Slide in Reihenfolge, über alle Code-Blöcke hinweg.
    public static func schritte(in slide: Slide) -> [Schritt] {
        HTMLFragment(slide.html).elemente("code").enumerated().flatMap { index, code -> [Schritt] in
            guard let angabe = code.attribut("data-steps"), let liste = try? lies(angabe) else { return [] }
            return liste.map { Schritt(block: index, zeilen: $0) }
        }
    }

    /// Fehler in Schrittangaben einer Slide. Kein Befund: Sie verletzen keine Regel des Regelwerks.
    public static func fehler(in slide: Slide) -> [Schrittfehler] {
        var nummer = 0
        return HTMLFragment(slide.html).elemente("code").compactMap { code -> Schrittfehler? in
            guard let angabe = code.attribut("data-steps") else { return nil }
            nummer += 1
            let zeilenAnzahl = code.text.components(separatedBy: "\n").count
            do {
                let zuViel = try lies(angabe).flatMap { $0 }.filter { $0 > zeilenAnzahl }
                guard let erste = zuViel.min() else { return nil }
                return Schrittfehler(slideID: slide.id,
                    meldung: "Code-Block \(nummer): Zeile \(erste) gibt es nicht, der Code hat \(zeilenAnzahl) Zeile\(zeilenAnzahl == 1 ? "" : "n").")
            } catch {
                return Schrittfehler(slideID: slide.id,
                    meldung: L("Code-Block \(String(nummer)): „\(angabe)“ ist keine gültige Schrittangabe. Beispiel: 2 | 3-5 | 7, 9"))
            }
        }
    }
}

/// Ein Fehler in der Schrittangabe eines Code-Blocks. Kein Befund, weil er keine Regel verletzt.
public struct Schrittfehler: Equatable, Sendable {
    public let slideID: Slide.ID
    public let meldung: String
}

// MARK: - Zeilenweises Rendern

extension CodeBlock {
    /// Teilt eingefärbtes HTML in Zeilen; offene Spans werden am Zeilenende geschlossen und neu geöffnet.
    static func zeilen(ausHTML html: String) -> [String] {
        var zeilen: [String] = []
        var aktuell = ""
        var offen: [String] = []
        var rest = Substring(html)
        while !rest.isEmpty {
            if rest.hasPrefix("<") {
                let ende = rest.firstIndex(of: ">").map { rest.index(after: $0) } ?? rest.endIndex
                let tag = String(rest[..<ende])
                if tag.hasPrefix("</") { if !offen.isEmpty { offen.removeLast() } }
                else if !tag.hasSuffix("/>") { offen.append(tag) }
                aktuell += tag
                rest = rest[ende...]
            } else if rest.first == "\n" {
                aktuell += String(repeating: "</span>", count: offen.count)
                zeilen.append(aktuell)
                aktuell = offen.joined()
                rest = rest.dropFirst()
            } else {
                let ende = rest.firstIndex { $0 == "<" || $0 == "\n" } ?? rest.endIndex
                aktuell += rest[..<ende]
                rest = rest[ende...]
            }
        }
        zeilen.append(aktuell)
        return zeilen
    }

    /// Umschließt jede Zeile mit `<span class="line">`, hervorgehobene mit zusätzlicher Klasse.
    static func mitZeilen(_ html: String, hervorgehoben: Set<Int>, diff: Bool = false) -> String {
        zeilen(ausHTML: html).enumerated().map { index, zeile in
            var klasse = hervorgehoben.contains(index + 1) ? "line highlighted" : "line"
            if diff {
                // Erstes Zeichen des Textes (ohne Tags): „+“ hinzugefügt, „-“ entfernt. Die Zeichen bleiben im Text stehen.
                let text = zeile.replacing(/<[^>]*>/, with: "")
                if text.hasPrefix("+") && !text.hasPrefix("+++") { klasse += " diff-added" }
                else if text.hasPrefix("-") && !text.hasPrefix("---") { klasse += " diff-removed" }
            }
            return #"<span class="\#(klasse)">\#(zeile)</span>"#
        }.joined()
    }
}
