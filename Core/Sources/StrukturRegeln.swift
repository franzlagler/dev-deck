import Foundation

// Further rules on structure and alternative texts (ADR 0034). Where the app can check only part of it, its
// Befunde are „Hinweis“ (ADR 0031) and the rest of the rule is in the rule catalog.

private func klassen(_ element: HTMLElement) -> Set<String> {
    Set((element.attribut("class") ?? "").split(whereSeparator: \.isWhitespace).map(String.init))
}

/// Paragraphs: every paragraph belongs in its own `<p>` (WCAG 1.3.1). The app reports text that sits directly in a `<div>` or
/// `<span>` or loose on the slide, and paragraphs separated by `<br><br>`. Both are only a hint: whether the
/// text really is a paragraph, it cannot tell. It no longer detects bullet lists (patterns at the start of a paragraph gave false hits).
struct AbsaetzeRegel: Regel {
    let id = RegelID.absaetze
    var standardStufe: Befund.Stufe { .zuPruefen }

    /// Elements in which text may appear: they are themselves a paragraph, a list item, a heading, a cell or a caption.
    private static let textelemente: Set<String> = [
        "p", "li", "dt", "dd", "th", "td", "caption", "figcaption", "pre", "blockquote", "summary", "label", "button", "option",
        "h1", "h2", "h3", "h4", "h5", "h6",
    ]
    /// Elements whose content is not running text of the slide.
    private static let ausgenommen: Set<String> = ["svg", "script", "style", "video", "audio", "textarea", "template", "noscript", "title"]

    func pruefe(_ slide: Slide) -> [Befund] {
        let fragment = HTMLFragment(slide.html)
        var befunde: [Befund] = []
        for absatz in fragment.elemente("p") where Self.hatDoppeltenUmbruch(absatz) {
            befunde.append(befund(slide, L("Ein Absatz ist mit <br><br> getrennt. Setze jeden Absatz in ein eigenes <p>.")))
        }
        for element in losenText(in: fragment.wurzel, imTextelement: false) {
            befunde.append(befund(slide, element.name == "#fragment"
                ? L("Text steht außerhalb eines <p>. Setze ihn in ein <p>.")
                : L("Text steht direkt in einem <\(element.name)> statt in einem <p>. Setze ihn in ein <p>.")))
        }
        return befunde
    }

    /// Elements with their own text outside a text element, the outermost one per hit.
    private func losenText(in element: HTMLElement, imTextelement: Bool) -> [HTMLElement] {
        guard !Self.ausgenommen.contains(element.name) else { return [] }
        let imText = imTextelement || Self.textelemente.contains(element.name)
        let hatText = element.kinderKnoten.contains { knoten in
            if case .text(let t) = knoten { !t.normalisiert.isEmpty } else { false }
        }
        if hatText && !imText { return [element] }
        return element.kinderKnoten.flatMap { knoten -> [HTMLElement] in
            if case .element(let kind) = knoten { losenText(in: kind, imTextelement: imText) } else { [] }
        }
    }

    private static func hatDoppeltenUmbruch(_ absatz: HTMLElement) -> Bool {
        var vorherUmbruch = false
        for knoten in absatz.kinderKnoten {
            switch knoten {
            case .element(let e) where e.name == "br":
                if vorherUmbruch { return true }
                vorherUmbruch = true
            case .text(let t) where t.normalisiert.isEmpty: break
            default: vorherUmbruch = false
            }
        }
        return false
    }
}

/// Use Bausteine appropriately: Ablauf, Zyklus and Pyramide as an ordered list, Hierarchie with a sublist (WCAG 1.3.1).
struct BausteineRegel: Regel {
    let id = RegelID.bausteine
    var standardStufe: Befund.Stufe { .zuPruefen }

    func pruefe(_ slide: Slide) -> [Befund] {
        let fragment = HTMLFragment(slide.html)
        var befunde: [Befund] = []
        for liste in fragment.elemente("ul") {
            for klasse in ["flow-horizontal", "flow-vertical", "cycle", "pyramid"] where klassen(liste).contains(klasse) {
                befunde.append(befund(slide, L("Ein Baustein mit Reihenfolge (class=\"\(klasse)\") braucht eine geordnete Liste: Nimm <ol> statt <ul>.")))
            }
        }
        for liste in fragment.alleElemente where ["ul", "ol"].contains(liste.name) && klassen(liste).contains("hierarchy") {
            let hatUnterliste = liste.kinder("li").contains { !$0.nachfahren("ul").isEmpty || !$0.nachfahren("ol").isEmpty }
            if !hatUnterliste {
                befunde.append(befund(slide, L("Eine Hierarchie (class=\"hierarchy\") braucht verschachtelte Listen: Ergänze eine Unterliste in einem <li>.")))
            }
        }
        return befunde
    }
}

/// Empty paragraphs: an empty <p> is mostly used as spacing. Not a WCAG violation, hence only a hint (ADR 0040).
struct LeereElementeRegel: Regel {
    let id = RegelID.leereElemente
    var standardStufe: Befund.Stufe { .zuPruefen }

    func pruefe(_ slide: Slide) -> [Befund] {
        LeereInhalte.leere(["p"], in: slide)
            .map { _ in befund(slide, L("Ein leeres <p> dient wohl als Abstand. Entferne es; Abstände kommen aus dem Theme.")) }
    }
}

/// Empty headings: screen readers read them out and list them in heading navigation (WCAG 1.3.1, 2.4.6).
struct LeereUeberschriftenRegel: Regel {
    let id = RegelID.leereUeberschriften

    func pruefe(_ slide: Slide) -> [Befund] {
        let fragment = HTMLFragment(slide.html)
        // An empty <h2> is reported by the rule „Folientitel“ if there is no <h2> with text; otherwise it would be duplicated here.
        let hatTitel = fragment.elemente("h2").contains { !$0.normalisierterText.isEmpty }
        return fragment.alleElemente
            .filter { ["h2", "h3", "h4", "h5", "h6"].contains($0.name) && !$0.istAusdruecklichDekorativ }
            .filter { $0.name != "h2" || hatTitel }
            .filter(Self.istLeer)
            .map { befund(slide, L("Eine leere <\($0.name)> steht in der Überschriftennavigation ohne Inhalt. Fülle sie oder entferne sie.")) }
    }

    /// Empty: no text and no image with alternative text (an `<img>` with non-empty `alt`, an `<svg>` with `<title>` or `aria-label`).
    private static func istLeer(_ ueberschrift: HTMLElement) -> Bool {
        guard ueberschrift.normalisierterText.isEmpty else { return false }
        let bildMitText = ueberschrift.nachfahren("img").contains { !($0.attribut("alt")?.normalisiert ?? "").isEmpty }
        let grafikMitText = ueberschrift.nachfahren("svg").contains { svg in
            !(svg.attribut("aria-label")?.normalisiert ?? "").isEmpty || svg.nachfahren("title").contains { !$0.normalisierterText.isEmpty }
        }
        return !bildMitText && !grafikMitText
    }
}

private enum LeereInhalte {
    private static let inhalt: [String] = ["img", "svg", "video", "audio", "canvas", "iframe", "picture"]

    static func leere(_ tags: Set<String>, in slide: Slide) -> [HTMLElement] {
        HTMLFragment(slide.html).alleElemente
            .filter { tags.contains($0.name) && !$0.istAusdruecklichDekorativ }
            .filter { element in
                element.normalisierterText.isEmpty && !inhalt.contains { !element.nachfahren($0).isEmpty }
            }
    }
}

/// Reading order: the order in the HTML counts; CSS that moves it needs checking (WCAG 1.3.2).
struct LesereihenfolgeRegel: Regel {
    let id = RegelID.lesereihenfolge

    private static var verschiebt: Regex<AnyRegexOutput> {
        // swiftlint:disable:next force_try
        try! Regex(#"(?i)(position\s*:\s*absolute|(^|[\s;{])order\s*:\s*-?\d|flex-direction\s*:\s*(row|column)-reverse)"#)
    }

    func pruefe(_ slide: Slide) -> [Befund] {
        let fragment = HTMLFragment(slide.html)
        let css = fragment.elemente("style").map(\.text).joined(separator: "\n")
            + "\n" + fragment.alleElemente.compactMap { $0.attribut("style") }.joined(separator: "\n")
        guard css.contains(Self.verschiebt) else { return [] }
        return [befund(slide, L("Das CSS verschiebt Inhalte (position: absolute, order oder row-reverse). Prüfe, ob die Lesereihenfolge noch stimmt."), stufe: .zuPruefen)]
    }
}

/// Good alternative texts: no filler phrase, no file name, not too long (WCAG 1.1.1).
struct AlternativtextQualitaetRegel: Regel {
    let id = RegelID.alternativtextQualitaet

    private static let floskeln = ["bild von", "bild:", "foto von", "grafik von", "image of", "picture of", "photo of", "graphic of"]

    func pruefe(_ slide: Slide) -> [Befund] {
        HTMLFragment(slide.html).elemente("img").compactMap { bild -> Befund? in
            guard !bild.istAusdruecklichDekorativ, let alt = bild.attribut("alt")?.normalisiert, !alt.isEmpty else { return nil }
            let klein = alt.lowercased()
            if Self.floskeln.contains(where: klein.hasPrefix) {
                return befund(slide, L("Der Alternativtext „\(alt)“ beginnt mit einer Floskel. Beschreibe direkt, was das Bild zeigt."), stufe: .zuPruefen)
            }
            if klein.wholeMatch(of: /[\w\-. ]+\.(png|jpe?g|gif|svg|webp|heic|tiff?)/) != nil {
                return befund(slide, L("Der Alternativtext „\(alt)“ ist ein Dateiname. Beschreibe, was das Bild zeigt."), stufe: .zuPruefen)
            }
            if alt.count > 125 {
                return befund(slide, L("Der Alternativtext ist länger als 125 Zeichen. Kürze ihn und gib die Details in einer Langbeschreibung an."), stufe: .zuPruefen)
            }
            return nil
        }
    }
}
