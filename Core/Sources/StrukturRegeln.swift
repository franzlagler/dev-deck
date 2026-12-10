import Foundation

// Further rules on structure and alternative texts (ADR 0034). Where the app can check only part of it, its
// Befunde are „Hinweis“ (ADR 0031) and the rest of the rule is in the rule catalog.

private func classes(_ element: HTMLElement) -> Set<String> {
    Set((element.attribute("class") ?? "").split(whereSeparator: \.isWhitespace).map(String.init))
}

/// Paragraphs: every paragraph belongs in its own `<p>` (WCAG 1.3.1). The app reports text that sits directly in a `<div>` or
/// `<span>` or loose on the slide, and paragraphs separated by `<br><br>`. Both are only a hint: whether the
/// text really is a paragraph, it cannot tell. It no longer detects bullet lists (patterns at the start of a paragraph gave false hits).
struct ParagraphsRule: Rule {
    let id = RuleID.paragraphs
    var standardStep: Finding.Step { .toCheck }

    /// Elements in which text may appear: they are themselves a paragraph, a list item, a heading, a cell or a caption.
    private static let textElements: Set<String> = [
        "p", "li", "dt", "dd", "th", "td", "caption", "figcaption", "pre", "blockquote", "summary", "label", "button", "option",
        "h1", "h2", "h3", "h4", "h5", "h6",
    ]
    /// Elements whose content is not running text of the slide.
    private static let exempt: Set<String> = ["svg", "script", "style", "video", "audio", "textarea", "template", "noscript", "title"]

    func check(_ slide: Slide) -> [Finding] {
        let fragment = HTMLFragment(slide.html)
        var findings: [Finding] = []
        for paragraph in fragment.elements("p") where Self.hasDoubleBreak(paragraph) {
            findings.append(finding(slide, L("Ein Absatz ist mit <br><br> getrennt. Setze jeden Absatz in ein eigenes <p>.")))
        }
        for element in solveText(in: fragment.root, inTextElement: false) {
            findings.append(finding(slide, element.name == "#fragment"
                ? L("Text steht außerhalb eines <p>. Setze ihn in ein <p>.")
                : L("Text steht direkt in einem <\(element.name)> statt in einem <p>. Setze ihn in ein <p>.")))
        }
        return findings
    }

    /// Elements with their own text outside a text element, the outermost one per hit.
    private func solveText(in element: HTMLElement, inTextElement: Bool) -> [HTMLElement] {
        guard !Self.exempt.contains(element.name) else { return [] }
        let inText = inTextElement || Self.textElements.contains(element.name)
        let hasText = element.childrenNode.contains { node in
            if case .text(let t) = node { !t.normalized.isEmpty } else { false }
        }
        if hasText && !inText { return [element] }
        return element.childrenNode.flatMap { node -> [HTMLElement] in
            if case .element(let kind) = node { solveText(in: kind, inTextElement: inText) } else { [] }
        }
    }

    private static func hasDoubleBreak(_ paragraph: HTMLElement) -> Bool {
        var beforeBreak = false
        for node in paragraph.childrenNode {
            switch node {
            case .element(let e) where e.name == "br":
                if beforeBreak { return true }
                beforeBreak = true
            case .text(let t) where t.normalized.isEmpty: break
            default: beforeBreak = false
            }
        }
        return false
    }
}

/// Use Bausteine appropriately: Ablauf, Zyklus and Pyramide as an ordered list, Hierarchie with a sublist (WCAG 1.3.1).
struct BuildingBlocksRule: Rule {
    let id = RuleID.buildingBlocks
    var standardStep: Finding.Step { .toCheck }

    func check(_ slide: Slide) -> [Finding] {
        let fragment = HTMLFragment(slide.html)
        var findings: [Finding] = []
        for list in fragment.elements("ul") {
            for className in ["flow-horizontal", "flow-vertical", "cycle", "pyramid"] where classes(list).contains(className) {
                findings.append(finding(slide, L("Ein Baustein mit Reihenfolge (class=\"\(className)\") braucht eine geordnete Liste: Nimm <ol> statt <ul>.")))
            }
        }
        for list in fragment.allElements where ["ul", "ol"].contains(list.name) && classes(list).contains("hierarchy") {
            let hasSublist = list.children("li").contains { !$0.descendants("ul").isEmpty || !$0.descendants("ol").isEmpty }
            if !hasSublist {
                findings.append(finding(slide, L("Eine Hierarchie (class=\"hierarchy\") braucht verschachtelte Listen: Ergänze eine Unterliste in einem <li>.")))
            }
        }
        return findings
    }
}

/// Empty paragraphs: an empty <p> is mostly used as spacing. Not a WCAG violation, hence only a hint (ADR 0040).
struct EmptyElementsRule: Rule {
    let id = RuleID.emptyElements
    var standardStep: Finding.Step { .toCheck }

    func check(_ slide: Slide) -> [Finding] {
        EmptyContents.empty(["p"], in: slide)
            .map { _ in finding(slide, L("Ein leeres <p> dient wohl als Abstand. Entferne es; Abstände kommen aus dem Theme.")) }
    }
}

/// Empty headings: screen readers read them out and list them in heading navigation (WCAG 1.3.1, 2.4.6).
struct EmptyHeadingsRule: Rule {
    let id = RuleID.emptyHeadings

    func check(_ slide: Slide) -> [Finding] {
        let fragment = HTMLFragment(slide.html)
        // An empty <h2> is reported by the rule „Folientitel“ if there is no <h2> with text; otherwise it would be duplicated here.
        let hasTitle = fragment.elements("h2").contains { !$0.normalizedText.isEmpty }
        return fragment.allElements
            .filter { ["h2", "h3", "h4", "h5", "h6"].contains($0.name) && !$0.isExplicitlyDecorative }
            .filter { $0.name != "h2" || hasTitle }
            .filter(Self.isEmpty)
            .map { finding(slide, L("Eine leere <\($0.name)> steht in der Überschriftennavigation ohne Inhalt. Fülle sie oder entferne sie.")) }
    }

    /// Empty: no text and no image with alternative text (an `<img>` with non-empty `alt`, an `<svg>` with `<title>` or `aria-label`).
    private static func isEmpty(_ heading: HTMLElement) -> Bool {
        guard heading.normalizedText.isEmpty else { return false }
        let imageWithText = heading.descendants("img").contains { !($0.attribute("alt")?.normalized ?? "").isEmpty }
        let graphicWithText = heading.descendants("svg").contains { svg in
            !(svg.attribute("aria-label")?.normalized ?? "").isEmpty || svg.descendants("title").contains { !$0.normalizedText.isEmpty }
        }
        return !imageWithText && !graphicWithText
    }
}

private enum EmptyContents {
    private static let content: [String] = ["img", "svg", "video", "audio", "canvas", "iframe", "picture"]

    static func empty(_ tags: Set<String>, in slide: Slide) -> [HTMLElement] {
        HTMLFragment(slide.html).allElements
            .filter { tags.contains($0.name) && !$0.isExplicitlyDecorative }
            .filter { element in
                element.normalizedText.isEmpty && !content.contains { !element.descendants($0).isEmpty }
            }
    }
}

/// Reading order: the order in the HTML counts; CSS that moves it needs checking (WCAG 1.3.2).
struct ReadingOrderRule: Rule {
    let id = RuleID.readingOrder

    private static var moves: Regex<AnyRegexOutput> {
        // swiftlint:disable:next force_try
        try! Regex(#"(?i)(position\s*:\s*absolute|(^|[\s;{])order\s*:\s*-?\d|flex-direction\s*:\s*(row|column)-reverse)"#)
    }

    func check(_ slide: Slide) -> [Finding] {
        let fragment = HTMLFragment(slide.html)
        let css = fragment.elements("style").map(\.text).joined(separator: "\n")
            + "\n" + fragment.allElements.compactMap { $0.attribute("style") }.joined(separator: "\n")
        guard css.contains(Self.moves) else { return [] }
        return [finding(slide, L("Das CSS verschiebt Inhalte (position: absolute, order oder row-reverse). Prüfe, ob die Lesereihenfolge noch stimmt."), step: .toCheck)]
    }
}

/// Good alternative texts: no filler phrase, no file name, not too long (WCAG 1.1.1).
struct TextAlternativeQualityRule: Rule {
    let id = RuleID.textAlternativeQuality

    private static let boilerplate = ["bild von", "bild:", "foto von", "grafik von", "image of", "picture of", "photo of", "graphic of"]

    func check(_ slide: Slide) -> [Finding] {
        HTMLFragment(slide.html).elements("img").compactMap { image -> Finding? in
            guard !image.isExplicitlyDecorative, let alt = image.attribute("alt")?.normalized, !alt.isEmpty else { return nil }
            let lowercase = alt.lowercased()
            if Self.boilerplate.contains(where: lowercase.hasPrefix) {
                return finding(slide, L("Der Alternativtext „\(alt)“ beginnt mit einer Floskel. Beschreibe direkt, was das Bild zeigt."), step: .toCheck)
            }
            if lowercase.wholeMatch(of: /[\w\-. ]+\.(png|jpe?g|gif|svg|webp|heic|tiff?)/) != nil {
                return finding(slide, L("Der Alternativtext „\(alt)“ ist ein Dateiname. Beschreibe, was das Bild zeigt."), step: .toCheck)
            }
            if alt.count > 125 {
                return finding(slide, L("Der Alternativtext ist länger als 125 Zeichen. Kürze ihn und gib die Details in einer Langbeschreibung an."), step: .toCheck)
            }
            return nil
        }
    }
}
