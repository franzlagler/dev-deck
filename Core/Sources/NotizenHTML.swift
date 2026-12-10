import Foundation

/// Wandelt Speaker Notes (einfaches Markdown) in HTML: Absätze, Zeilenumbrüche, Listen, fett, kursiv.
/// Code gibt es in Notizen nicht; Backticks bleiben Text.
/// Alles andere wird maskiert, eigenes HTML in Notizen erscheint als Text.
public enum NotizenHTML {
    public static func html(_ notizen: String) -> String {
        let text = notizen.replacingOccurrences(of: "\r\n", with: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "" }
        return text.split(separator: /\n[ \t]*\n/).map { block(String($0)) }.joined(separator: "\n")
    }

    private static func block(_ block: String) -> String {
        let rohe = block.split(separator: "\n").map(String.init)
        let punkte = rohe.compactMap(listenpunkt)
        if !punkte.isEmpty, punkte.count == rohe.count {
            var i = 0
            return liste(punkte, &i, ebene: punkte[0].ebene)
        }
        let zeilen = rohe.map { $0.trimmingCharacters(in: .whitespaces) }
        return "<p>" + zeilen.map(inline).joined(separator: "<br>") + "</p>"
    }

    /// Ein Listenpunkt: Ebene (zwei Leerzeichen je Ebene), nummeriert oder nicht, Inhalt.
    struct Punkt { let ebene: Int; let nummeriert: Bool; let inhalt: String }

    static func listenpunkt(_ zeile: String) -> Punkt? {
        guard let t = zeile.firstMatch(of: /^( *)(?:[-*]|(\d+)\.)\s(.*)$/) else { return nil }
        return Punkt(ebene: t.1.count / 2, nummeriert: t.2 != nil, inhalt: String(t.3))
    }

    /// Liste ab `i`; tiefere Punkte werden zur Unterliste des vorigen Punkts.
    private static func liste(_ punkte: [Punkt], _ i: inout Int, ebene: Int) -> String {
        let tag = punkte[i].nummeriert ? "ol" : "ul"
        var html = "<\(tag)>"
        while i < punkte.count, punkte[i].ebene >= ebene {
            html += "<li>" + inline(punkte[i].inhalt)
            i += 1
            if i < punkte.count, punkte[i].ebene > ebene {
                html += liste(punkte, &i, ebene: punkte[i].ebene)
            }
            html += "</li>"
        }
        return html + "</\(tag)>"
    }

    private static func inline(_ text: String) -> String {
        CodeBlock.maskiert(text)
            .replacing(/\*\*([^*]+)\*\*/) { "<strong>\($0.1)</strong>" }
            .replacing(/\*([^*]+)\*/) { "<em>\($0.1)</em>" }
    }
}
