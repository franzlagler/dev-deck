/// Ein Element des geparsten Slide-Fragments.
final class HTMLElement {
    let name: String
    let attribute: [String: String]
    var kinderKnoten: [HTMLKnoten] = []

    init(name: String, attribute: [String: String]) {
        self.name = name
        self.attribute = attribute
    }

    func attribut(_ name: String) -> String? {
        attribute[name.lowercased()]
    }

    /// Direkte Kindelemente mit dem angegebenen Tag-Namen.
    func kinder(_ tag: String) -> [HTMLElement] {
        kinderKnoten.compactMap {
            if case .element(let e) = $0, e.name == tag.lowercased() { e } else { nil }
        }
    }

    /// Alle Nachfahren in Dokumentreihenfolge.
    var alleNachfahren: [HTMLElement] {
        kinderKnoten.flatMap { knoten -> [HTMLElement] in
            if case .element(let e) = knoten { [e] + e.alleNachfahren } else { [] }
        }
    }

    /// Nachfahren mit dem angegebenen Tag-Namen in Dokumentreihenfolge.
    func nachfahren(_ tag: String) -> [HTMLElement] {
        alleNachfahren.filter { $0.name == tag.lowercased() }
    }

    /// Gesamter enthaltener Text.
    var text: String {
        kinderKnoten.map {
            switch $0 {
            case .text(let t): t
            case .element(let e): e.text
            }
        }.joined()
    }

    /// Enthaltener Text mit zusammengefassten Leerzeichen.
    var normalisierterText: String { text.normalisiert }

    /// Ob das Element ausdrücklich als dekorativ bzw. für Hilfstechnologien unsichtbar markiert ist.
    var istAusdruecklichDekorativ: Bool {
        let rolle = attribut("role")?.lowercased()
        return rolle == "presentation" || rolle == "none" || attribut("aria-hidden")?.lowercased() == "true"
    }
}

enum HTMLKnoten {
    case element(HTMLElement)
    case text(String)
}

/// Ein geparstes Slide-Fragment.
///
/// Bewusst ein eigener, toleranter Parser: Der HTML-Modus von `XMLDocument` verwirft u. a. `<svg>`
/// vollständig, wodurch Regeln ins Leere prüfen würden. WebKit ist im Core tabu (ADR 0004).
struct HTMLFragment {
    let wurzel: HTMLElement

    init(_ html: String) {
        wurzel = HTMLParser(html).parse()
    }

    var alleElemente: [HTMLElement] { wurzel.alleNachfahren }

    func elemente(_ tag: String) -> [HTMLElement] {
        wurzel.nachfahren(tag)
    }
}

extension String {
    /// Zusammengefasste Leerzeichen, ohne Rand.
    var normalisiert: String {
        split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

/// Dekodiert HTML-Entitäten (`&lt;`, `&amp;`, `&#65;` …) in einem Text.
func htmlDekodiert(_ text: String) -> String {
    HTMLParser.dekodiere(text)
}

// MARK: - Parser

private final class HTMLParser {
    private static let leereElemente: Set<String> = [
        "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr",
    ]
    private static let rohtextElemente: Set<String> = ["style", "script", "textarea"]

    private let zeichen: [Character]
    private var pos = 0
    private var stapel: [HTMLElement]

    init(_ html: String) {
        zeichen = Array(html)
        stapel = [HTMLElement(name: "#fragment", attribute: [:])]
    }

    func parse() -> HTMLElement {
        var text = ""
        while pos < zeichen.count {
            if zeichen[pos] == "<", let ende = versucheTag() {
                fuegeTextHinzu(&text)
                ende()
            } else {
                text.append(zeichen[pos])
                pos += 1
            }
        }
        fuegeTextHinzu(&text)
        return stapel[0]
    }

    private func fuegeTextHinzu(_ text: inout String) {
        guard !text.isEmpty else { return }
        stapel.last!.kinderKnoten.append(.text(Self.dekodiere(text)))
        text = ""
    }

    /// Liest an `pos` ein Tag, einen Kommentar oder eine Deklaration.
    /// Gibt `nil` zurück, wenn dort kein Tag beginnt (das `<` ist dann Text).
    private func versucheTag() -> (() -> Void)? {
        let start = pos
        if beginntMit("<!--") {
            pos = finde("-->").map { $0 + 3 } ?? zeichen.count
            return {}
        }
        if beginntMit("<!") || beginntMit("<?") {
            pos = finde(">").map { $0 + 1 } ?? zeichen.count
            return {}
        }
        pos += 1
        let istEndTag = pos < zeichen.count && zeichen[pos] == "/"
        if istEndTag { pos += 1 }
        guard pos < zeichen.count, zeichen[pos].isLetter else {
            pos = start
            return nil
        }
        let name = liesName().lowercased()

        if istEndTag {
            pos = finde(">").map { $0 + 1 } ?? zeichen.count
            return { [self] in schliesse(name) }
        }

        let (attribute, selbstschliessend) = liesAttribute()
        let element = HTMLElement(name: name, attribute: attribute)

        if Self.rohtextElemente.contains(name) && !selbstschliessend {
            let inhaltStart = pos
            let inhaltEnde = findeOhneGrossKlein("</\(name)") ?? zeichen.count
            let inhalt = String(zeichen[inhaltStart..<inhaltEnde])
            element.kinderKnoten.append(.text(inhalt))
            pos = inhaltEnde
            if pos < zeichen.count { pos = finde(">").map { $0 + 1 } ?? zeichen.count }
            return { [self] in stapel.last!.kinderKnoten.append(.element(element)) }
        }

        return { [self] in
            stapel.last!.kinderKnoten.append(.element(element))
            if !selbstschliessend && !Self.leereElemente.contains(name) {
                oeffne(element)
            }
        }
    }

    private func oeffne(_ element: HTMLElement) {
        stapel.append(element)
    }

    /// Schließt das zuletzt geöffnete Element mit diesem Namen samt allem, was darin noch offen ist.
    /// Unpassende End-Tags werden ignoriert.
    private func schliesse(_ name: String) {
        guard let index = stapel.lastIndex(where: { $0.name == name }), index > 0 else { return }
        stapel.removeSubrange(index...)
    }

    private func liesName() -> String {
        var name = ""
        while pos < zeichen.count, zeichen[pos].isLetter || zeichen[pos].isNumber || "-:_.".contains(zeichen[pos]) {
            name.append(zeichen[pos])
            pos += 1
        }
        return name
    }

    private func liesAttribute() -> ([String: String], Bool) {
        var attribute: [String: String] = [:]
        while pos < zeichen.count {
            ueberspringeLeerraum()
            guard pos < zeichen.count else { break }
            if zeichen[pos] == ">" {
                pos += 1
                return (attribute, false)
            }
            if zeichen[pos] == "/" {
                pos += 1
                ueberspringeLeerraum()
                if pos < zeichen.count, zeichen[pos] == ">" {
                    pos += 1
                    return (attribute, true)
                }
                continue
            }
            var name = ""
            while pos < zeichen.count, !zeichen[pos].isWhitespace, !"=>/".contains(zeichen[pos]) {
                name.append(zeichen[pos])
                pos += 1
            }
            ueberspringeLeerraum()
            var wert = ""
            if pos < zeichen.count, zeichen[pos] == "=" {
                pos += 1
                ueberspringeLeerraum()
                if pos < zeichen.count, zeichen[pos] == "\"" || zeichen[pos] == "'" {
                    let anfuehrung = zeichen[pos]
                    pos += 1
                    while pos < zeichen.count, zeichen[pos] != anfuehrung {
                        wert.append(zeichen[pos])
                        pos += 1
                    }
                    pos += 1
                } else {
                    while pos < zeichen.count, !zeichen[pos].isWhitespace, zeichen[pos] != ">" {
                        wert.append(zeichen[pos])
                        pos += 1
                    }
                }
            }
            if !name.isEmpty {
                attribute[name.lowercased()] = Self.dekodiere(wert)
            }
        }
        return (attribute, false)
    }

    private func ueberspringeLeerraum() {
        while pos < zeichen.count, zeichen[pos].isWhitespace { pos += 1 }
    }

    private func beginntMit(_ muster: String) -> Bool {
        let m = Array(muster)
        return pos + m.count <= zeichen.count && Array(zeichen[pos..<pos + m.count]) == m
    }

    private func finde(_ muster: String) -> Int? {
        let m = Array(muster)
        guard m.count <= zeichen.count else { return nil }
        var i = pos
        while i + m.count <= zeichen.count {
            if Array(zeichen[i..<i + m.count]) == m { return i }
            i += 1
        }
        return nil
    }

    private func findeOhneGrossKlein(_ muster: String) -> Int? {
        let m = Array(muster.lowercased())
        var i = pos
        while i + m.count <= zeichen.count {
            if zeichen[i..<i + m.count].map({ Character($0.lowercased()) }) == m { return i }
            i += 1
        }
        return nil
    }

    // MARK: Entitäten

    private static let benannteEntitaeten: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{00A0}",
        "auml": "ä", "ouml": "ö", "uuml": "ü", "Auml": "Ä", "Ouml": "Ö", "Uuml": "Ü", "szlig": "ß",
        "copy": "©", "ndash": "–", "mdash": "—", "hellip": "…", "rarr": "→", "larr": "←",
    ]

    static func dekodiere(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var ergebnis = ""
        var rest = Substring(text)
        while let amp = rest.firstIndex(of: "&") {
            ergebnis += rest[..<amp]
            let nachAmp = rest[rest.index(after: amp)...]
            if let semikolon = nachAmp.prefix(10).firstIndex(of: ";"),
               let ersetzt = ersetze(String(nachAmp[..<semikolon])) {
                ergebnis += ersetzt
                rest = nachAmp[nachAmp.index(after: semikolon)...]
            } else {
                ergebnis += "&"
                rest = nachAmp
            }
        }
        return ergebnis + rest
    }

    private static func ersetze(_ name: String) -> String? {
        if name.hasPrefix("#x") || name.hasPrefix("#X") {
            return UInt32(name.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String($0) }
        }
        if name.hasPrefix("#") {
            return UInt32(name.dropFirst()).flatMap(Unicode.Scalar.init).map { String($0) }
        }
        return benannteEntitaeten[name]
    }
}
