import Foundation

/// Textfassung: barrierefreier Begleittext zu einem visuellen Export (ADR 0008).
/// Eine einzelne HTML-Datei ohne Gestaltung – kein CSS, kein JavaScript, keine Medien.
/// Bilder stehen als ihre Textalternative darin, Code vollständig als Text, Bausteine als normale Listen.
public enum Textfassung {
    /// - Parameter mitNotizen: Speaker Notes aufnehmen – genau dann, wenn sie auch im PDF stehen.
    public static func html(fuer deck: Deck, mitNotizen: Bool, autor: String = "") -> String {
        let texte = Decktexte(sprache: deck.sprache)
        let titel = deck.slides.first?.folientitel ?? texte.praesentation
        let anzahl = deck.slides.count
        let folien = deck.slides.enumerated().map { index, slide -> String in
            let ueberschrift = texte.folieNummer(index + 1) + (slide.folientitel.map { ": \($0)" } ?? "")
            var block = "<section>\n<h2>\(CodeBlock.maskiert(ueberschrift))</h2>\n"
            block += inhalt(slide, texte: texte)
            let notizen = NotizenHTML.html(slide.notizen)
            if mitNotizen, !notizen.isEmpty {
                block += "\n<h3>\(texte.speakerNotes)</h3>\n" + notizen
            }
            return block + "\n</section>"
        }.joined(separator: "\n")

        return """
        <!doctype html>
        <html lang="\(attribut(deck.sprache))">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">\(HTMLExport.autorMeta(autor))
        <title>\(CodeBlock.maskiert(titel)) – \(texte.textfassung)</title>
        </head>
        <body>
        <main>
        <h1>\(CodeBlock.maskiert(titel))</h1>
        <p>\(texte.textfassungEinleitung(anzahl))</p>
        \(folien)
        </main>
        </body>
        </html>
        """
    }

    // MARK: Inhalt einer Slide

    /// Der Folieninhalt ohne Gestaltung. Der Folientitel (`<h2>`) steckt bereits in der Folienüberschrift;
    /// die weiteren Überschriften der Folie liegen schon ab `<h3>` darunter (ADR 0035).
    static func inhalt(_ slide: Slide, texte: Decktexte = Decktexte(sprache: "de")) -> String {
        let wurzel = HTMLFragment(slide.html).wurzel
        let titelElement = slide.folientitel == nil ? nil
            : wurzel.nachfahren("h2").first { !$0.normalisierterText.isEmpty }
        return wurzel.kinderKnoten
            .map { serialisiere($0, eltern: wurzel, titel: titelElement, texte: texte) }
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static let leereElemente: Set<String> = ["area", "base", "br", "col", "embed", "hr", "img", "input",
                                                      "link", "meta", "source", "track", "wbr"]
    /// Elemente, die nur Gestaltung oder Verhalten tragen.
    private static let entfallendeElemente: Set<String> = ["style", "script", "template", "noscript", "link", "meta"]
    /// Elemente, in denen eine Textalternative als eigener Absatz stehen darf.
    private static let blockEltern: Set<String> = ["#fragment", "div", "section", "article", "aside", "figure",
                                                   "main", "header", "footer", "blockquote", "li", "td", "th", "dd"]
    /// Attribute mit Bedeutung; alles andere (class, style, data-*) ist Gestaltung.
    private static let erhalteneAttribute: Set<String> = [
        "href", "lang", "dir", "id", "colspan", "rowspan", "scope", "headers", "abbr", "datetime", "cite",
        "start", "reversed", "aria-label", "aria-labelledby", "aria-describedby",
    ]

    private static func serialisiere(_ knoten: HTMLKnoten, eltern: HTMLElement, titel: HTMLElement?, texte: Decktexte) -> String {
        switch knoten {
        case .text(let text):
            return CodeBlock.maskiert(text)
        case .element(let e):
            if entfallendeElemente.contains(e.name) || e.attribut("hidden") != nil
                || e.attribut("aria-hidden")?.lowercased() == "true" || e === titel {
                return ""
            }
            switch e.name {
            case "img":
                let alt = e.attribut("alt")?.normalisiert ?? ""
                return e.istAusdruecklichDekorativ || alt.isEmpty ? "" : alternative(texte.bild(alt), in: eltern)
            case "svg":
                let name = (e.attribut("aria-label") ?? e.kinder("title").first?.text ?? "").normalisiert
                return e.istAusdruecklichDekorativ || name.isEmpty ? "" : alternative(texte.grafik(name), in: eltern)
            case "video", "audio":
                // Statt des Videos steht seine Bildunterschrift in der Textfassung (ADR 0014).
                return ""
            case "code" where eltern.name == "pre":
                return "<code>\(CodeBlock.maskiert(e.text))</code>"
            default:
                break
            }
            let name = e.name
            let attribute = e.attribute.keys.filter(erhalteneAttribute.contains).sorted()
                .map { " \($0)=\"\(attribut(e.attribute[$0]!))\"" }.joined()
            let kopf = "<\(name)\(attribute)>"
            if leereElemente.contains(e.name) { return kopf }
            var inhalt = e.kinderKnoten.map { serialisiere($0, eltern: e, titel: titel, texte: texte) }.joined()
            // Callouts: Ohne Symbol steht ihre Bezeichnung als Text davor (ADR 0026).
            let klassen = (e.attribut("class") ?? "").split(separator: " ")
            if let variante = CalloutVariante.allCases.first(where: { klassen.contains(Substring("callout-\($0.rawValue)")) }) {
                inhalt = "<p><strong>\(CodeBlock.maskiert(variante.bezeichnung(sprache: texte.deutsch ? "de" : "en"))):</strong></p>" + inhalt
            }
            return kopf + inhalt + "</\(name)>"
        }
    }

    /// Textalternative an Stelle eines Bildes: als Absatz, wo einer stehen darf, sonst als Text im Fluss.
    private static func alternative(_ text: String, in eltern: HTMLElement) -> String {
        let maskiert = CodeBlock.maskiert(text)
        return blockEltern.contains(eltern.name) ? "<p>\(maskiert)</p>" : maskiert
    }

    private static func attribut(_ wert: String) -> String {
        CodeBlock.maskiert(wert).replacingOccurrences(of: "\"", with: "&quot;")
    }
}
