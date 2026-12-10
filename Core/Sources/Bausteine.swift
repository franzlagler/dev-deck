import Foundation

/// Bausteine: grafische Darstellung von Listen über Klassen (`flow-horizontal`, `flow-vertical`, `group-horizontal`,
/// `group-vertical`, `hierarchy`, `box`); `<mark>` um den ganzen Text eines Eintrags hebt den Kasten hervor (ADR 0024).
/// Die Slide bleibt eine gewöhnliche Liste; das Gerüst bereitet sie beim Anzeigen auf.
public enum Bausteine {

    /// Bereitet das HTML einer Slide für die Anzeige auf:
    /// - Hierarchien: Der Text jedes Eintrags (vor einer Unterliste) wird in `<span class="node">` gefasst.
    /// - Einträge, deren ganzer Text (vor einer Unterliste) in `<mark>` steht, bekommen `data-highlight`: Das Gerüst
    ///   färbt dann den ganzen Kasten. Ein `<mark>` mitten im Text markiert nur die Stelle – das kann CSS allein nicht unterscheiden.
    /// - Alle Listen bekommen `role="list"`: Ihre Aufzählungszeichen zeichnet das Gerüst selbst (`list-style: none`),
    ///   und WebKit sagt Listen ohne eingebaute Zeichen sonst nicht als Liste an.
    /// - Callouts (`callout-info` …) bekommen vorn das Symbol ihrer Variante mit der Bezeichnung in der Sprache des
    ///   Decks als `aria-label` (ADR 0026).
    static func bereite(_ html: String, sprache: String = "de", radius: Double = 12, donutLuecke: Double = 8) -> String {
        var ergebnis = html
        if ergebnis.contains("chart-") { ergebnis = Diagramme.bereite(ergebnis, sprache: sprache, radius: radius, luecke: donutLuecke) }
        if ergebnis.contains("callout-") { ergebnis = mitCalloutSymbol(ergebnis, sprache: sprache) }
        if ergebnis.contains("hierarchy") { ergebnis = bereiteHierarchien(ergebnis) }
        if ergebnis.contains("<mark") { ergebnis = markiereHervorgehobeneEintraege(ergebnis) }
        return ergaenzeListenrolle(ergebnis)
    }

    // MARK: Callout-Symbol

    private static func mitCalloutSymbol(_ html: String, sprache: String) -> String {
        html.replacing(/<([a-zA-Z][a-zA-Z0-9]*)(\s[^<>]*?\bclass=(["'])(?:[^"']*\s)?callout-(info|success|warning|error)(?:\s[^"']*)?\3[^<>]*)>(?!<span class="callout-symbol")/) { treffer in
            guard let variante = CalloutVariante(rawValue: String(treffer.4)) else { return String(treffer.0) }
            let name = variante.bezeichnung(sprache: sprache)
            return String(treffer.0) + #"<span class="callout-symbol" role="img" aria-label="\#(name)"></span>"#
        }
    }

    // MARK: Hervorgehobene Einträge

    private static func markiereHervorgehobeneEintraege(_ html: String) -> String {
        html.replacing(/<li\b([^<>]*)>(\s*(?:<span class="node">)?\s*<mark\b[^<>]*>(?:(?!<\/?mark\b).)*<\/mark>\s*(?:<\/span>)?\s*)(?=<ul\b|<ol\b|<\/li>)/.dotMatchesNewlines()) { treffer in
            treffer.1.contains("data-highlight") ? String(treffer.0) : "<li\(treffer.1) data-highlight>\(treffer.2)"
        }
    }

    // MARK: Listenrolle

    private static func ergaenzeListenrolle(_ html: String) -> String {
        html.replacing(/<(ol|ul)\b([^>]*)>/) { treffer in
            let attribute = String(treffer.2)
            guard !attribute.contains("role=") else { return String(treffer.0) }
            return "<\(treffer.1)\(attribute) role=\"list\">"
        }
    }

    // MARK: Hierarchie

    private static func bereiteHierarchien(_ html: String) -> String {
        var ergebnis = html
        // Von hinten nach vorn ersetzen, damit frühere Positionen gültig bleiben.
        for bereich in hierarchieBereiche(in: html).reversed() {
            let start = String.Index(utf16Offset: bereich.lowerBound, in: html)
            let ende = String.Index(utf16Offset: bereich.upperBound, in: html)
            let original = String(html[start..<ende])
            guard let wurzel = HTMLFragment(original).wurzel.kinder("ul").first ?? HTMLFragment(original).wurzel.kinder("ol").first
            else { continue }
            let oeffnend = String(original[..<(original.firstIndex(of: ">").map { original.index(after: $0) } ?? original.endIndex)])
            let schliessend = "</\(wurzel.name)>"
            var neu = oeffnend
            for kind in wurzel.kinderKnoten { neu += serialisiere(kind, inHierarchie: true) }
            neu += schliessend
            ergebnis.replaceSubrange(
                String.Index(utf16Offset: bereich.lowerBound, in: ergebnis)..<String.Index(utf16Offset: bereich.upperBound, in: ergebnis),
                with: neu)
        }
        return ergebnis
    }

    /// UTF-16-Bereiche aller äußersten `<ul|ol class="…hierarchy…">…</ul|ol>`.
    private static func hierarchieBereiche(in html: String) -> [Range<Int>] {
        var bereiche: [Range<Int>] = []
        let tags = html.matches(of: /<(\/?)(ul|ol)\b([^>]*)>/)
        var tiefe = 0
        var start: Int?
        for tag in tags {
            let position = tag.range.lowerBound.utf16Offset(in: html)
            if tag.1.isEmpty {
                if start == nil, tag.3.contains("hierarchy"),
                   String(tag.3).firstMatch(of: /\bclass="[^"]*\bhierarchy\b[^"]*"/) != nil {
                    start = position
                    tiefe = 0
                }
                if start != nil { tiefe += 1 }
            } else if let s = start {
                tiefe -= 1
                if tiefe == 0 {
                    bereiche.append(s..<tag.range.upperBound.utf16Offset(in: html))
                    start = nil
                }
            }
        }
        return bereiche
    }

    private static let leereElemente: Set<String> = ["area", "base", "br", "col", "embed", "hr", "img", "input",
                                                      "link", "meta", "source", "track", "wbr"]
    private static let rohtextElemente: Set<String> = ["style", "script", "textarea"]

    /// Schreibt einen Knoten zurück als HTML; innerhalb einer Hierarchie mit Knoten-Kästen und Listenrolle.
    private static func serialisiere(_ knoten: HTMLKnoten, inHierarchie: Bool, roh: Bool = false) -> String {
        switch knoten {
        case .text(let t):
            return roh ? t : CodeBlock.maskiert(t)
        case .element(let e):
            var attribute = e.attribute
            let istListe = e.name == "ul" || e.name == "ol"
            if inHierarchie, istListe, attribute["role"] == nil { attribute["role"] = "list" }
            let kopf = "<\(e.name)" + attribute.keys.sorted().map { " \($0)=\"\(maskiertAttribut(attribute[$0]!))\"" }.joined() + ">"
            if leereElemente.contains(e.name) { return kopf }
            let istRoh = rohtextElemente.contains(e.name)

            var inhalt = ""
            if inHierarchie, e.name == "li" {
                // Text vor der ersten Unterliste wird zum Knoten-Kasten.
                let grenze = e.kinderKnoten.firstIndex { k in
                    if case .element(let kind) = k { return kind.name == "ul" || kind.name == "ol" } else { return false }
                } ?? e.kinderKnoten.count
                let vorne = e.kinderKnoten[..<grenze].map { serialisiere($0, inHierarchie: true) }.joined()
                if !vorne.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    inhalt += #"<span class="node">"# + vorne + "</span>"
                }
                inhalt += e.kinderKnoten[grenze...].map { serialisiere($0, inHierarchie: true) }.joined()
            } else {
                inhalt = e.kinderKnoten.map { serialisiere($0, inHierarchie: inHierarchie, roh: istRoh) }.joined()
            }
            return kopf + inhalt + "</\(e.name)>"
        }
    }

    private static func maskiertAttribut(_ wert: String) -> String {
        wert.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "\"", with: "&quot;")
    }
}
