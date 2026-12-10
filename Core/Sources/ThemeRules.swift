import Foundation

/// Rule “Contrast in the theme”: the color Tokens of the Theme keep their minimum contrast (WCAG 1.4.3).
/// In version 1 only the Theme is checked; together with the rule “Colors from the theme” this holds for every slide.
struct ContrastRule: Rule {
    let id = RuleID.contrast

    func checkDeck(_ deck: Deck) -> [Finding] {
        pairFindings(deck) + deck.theme.backgroundProblems.map {
            Finding(rule: id, slideID: nil, message: "Theme: \(DesignSchema.rangeName($0.range)): \($0.message)")
        }
    }

    private func pairFindings(_ deck: Deck) -> [Finding] {
        deck.theme.contrastPairs.compactMap { pair in
            guard let front = RGBColor(css: deck.theme.value(pair.foreground)),
                  let back = RGBColor(css: deck.theme.value(pair.background)) else { return nil }
            let contrast = front.contrast(to: back)
            guard contrast < pair.minimum else { return nil }
            let actual = String(format: "%.2f", contrast)
            let expected = pair.minimum == pair.minimum.rounded() ? String(Int(pair.minimum)) : String(pair.minimum)
            return Finding(rule: id, slideID: nil,
                          message: L("Theme: \(TokenSchema.titleText(pair.foreground)) on \(TokenSchema.titleText(pair.background)) has only \(actual) : 1 contrast, \(expected) : 1 is required.")
                            + (pair.reasonText.map { L(" (design option: \($0))") } ?? ""))
        }
    }
}

/// Rule “Colors from the theme”: colors in slides preferably come from Theme Tokens so that the Theme's contrast check holds for the
/// whole slide. Fixed colors are a hint (ADR 0040). Checked are CSS (blocks and style attributes) and color attributes in inline SVG;
/// media (image files) are not.
struct TokenColorsRule: Rule {
    let id = RuleID.tokenColors

    func check(_ slide: Slide) -> [Finding] {
        let fragment = HTMLFragment(slide.html)
        var found: [String] = []

        for block in fragment.elements("style") {
            found += Self.colorLiterals(inCSS: block.text)
        }
        for element in fragment.allElements {
            if let style = element.attribute("style") {
                found += Self.colorLiterals(inCSS: "x{\(style)}")
            }
            for attribute in Self.svgColorAttributes {
                if let value = element.attribute(attribute) {
                    found += Self.literals(inValue: value, colorProperty: true)
                }
            }
            if element.name == "font", let value = element.attribute("color") {
                found.append(value)
            }
        }

        // Fixed colors are a hint, never a violation (ADR 0040): the app cannot secure their contrast.
        guard !found.isEmpty else { return [] }
        let examples = Array(Set(found)).sorted().prefix(3).map { "„\($0)“" }.joined(separator: ", ")
        return [finding(slide, L("Fixed colors in the slide (\(examples)). The app cannot ensure their contrast. Colors from the theme are better: classes like muted or box and <mark> for emphasis."), step: .toCheck)]
    }

    // MARK: Detection

    static let svgColorAttributes = ["fill", "stroke", "stop-color", "flood-color", "lighting-color", "color"]

    private static let allowedKeywords: Set<String> = [
        "transparent", "currentcolor", "inherit", "initial", "unset", "revert", "revert-layer", "none",
    ]

    /// Color literals in declarations of a CSS text.
    static func colorLiterals(inCSS css: String) -> [String] {
        let cleaned = removeCommentsTextsAndURLs(css)
        var result: [String] = []
        for hits in cleaned.matches(of: /([-\w]+)\s*:\s*([^;{}]+)/) {
            let property = String(hits.1).lowercased()
            let isColor = property.hasPrefix("--") || property.contains("color")
                || colorProperties.contains(where: { property.hasPrefix($0) })
            result += literals(inValue: String(hits.2), colorProperty: isColor)
        }
        return result
    }

    /// Color literals in a single value. Names like “red” count only for color properties.
    static func literals(inValue value: String, colorProperty: Bool) -> [String] {
        var result: [String] = []
        for hits in value.matches(of: /#[0-9a-fA-F]{3,8}\b/) {
            result.append(String(hits.0))
        }
        for hits in value.matches(of: /(?i)\b(rgba?|hsla?|hwb|lab|lch|oklab|oklch|color|color-mix|light-dark)\s*\(/) {
            result.append(String(hits.1).lowercased() + "(…)")
        }
        if colorProperty {
            for word in value.lowercased().split(whereSeparator: { !$0.isLetter }) {
                let w = String(word)
                if namedColors.contains(w), !allowedKeywords.contains(w) { result.append(w) }
            }
        }
        return result
    }

    private static func removeCommentsTextsAndURLs(_ css: String) -> String {
        css.replacing(/\/\*[\s\S]*?\*\//, with: " ")
            .replacing(/(?i)url\([^)]*\)/, with: "url()")
            .replacing(/"[^"]*"|'[^']*'/, with: "\"\"")
    }

    private static let colorProperties = [
        "background", "border", "outline", "fill", "stroke", "box-shadow", "text-shadow",
        "text-decoration", "column-rule", "caret", "accent", "scrollbar",
    ]

    /// CSS color names (CSS Color Module Level 4).
    static let namedColors: Set<String> = [
        "aliceblue", "antiquewhite", "aqua", "aquamarine", "azure", "beige", "bisque", "black", "blanchedalmond",
        "blue", "blueviolet", "brown", "burlywood", "cadetblue", "chartreuse", "chocolate", "coral",
        "cornflowerblue", "cornsilk", "crimson", "cyan", "darkblue", "darkcyan", "darkgoldenrod", "darkgray",
        "darkgreen", "darkgrey", "darkkhaki", "darkmagenta", "darkolivegreen", "darkorange", "darkorchid",
        "darkred", "darksalmon", "darkseagreen", "darkslateblue", "darkslategray", "darkslategrey",
        "darkturquoise", "darkviolet", "deeppink", "deepskyblue", "dimgray", "dimgrey", "dodgerblue",
        "firebrick", "floralwhite", "forestgreen", "fuchsia", "gainsboro", "ghostwhite", "gold", "goldenrod",
        "gray", "green", "greenyellow", "grey", "honeydew", "hotpink", "indianred", "indigo", "ivory", "khaki",
        "lavender", "lavenderblush", "lawngreen", "lemonchiffon", "lightblue", "lightcoral", "lightcyan",
        "lightgoldenrodyellow", "lightgray", "lightgreen", "lightgrey", "lightpink", "lightsalmon",
        "lightseagreen", "lightskyblue", "lightslategray", "lightslategrey", "lightsteelblue", "lightyellow",
        "lime", "limegreen", "linen", "magenta", "maroon", "mediumaquamarine", "mediumblue", "mediumorchid",
        "mediumpurple", "mediumseagreen", "mediumslateblue", "mediumspringgreen", "mediumturquoise",
        "mediumvioletred", "midnightblue", "mintcream", "mistyrose", "moccasin", "navajowhite", "navy",
        "oldlace", "olive", "olivedrab", "orange", "orangered", "orchid", "palegoldenrod", "palegreen",
        "paleturquoise", "palevioletred", "papayawhip", "peachpuff", "peru", "pink", "plum", "powderblue",
        "purple", "rebeccapurple", "red", "rosybrown", "royalblue", "saddlebrown", "salmon", "sandybrown",
        "seagreen", "seashell", "sienna", "silver", "skyblue", "slateblue", "slategray", "slategrey", "snow",
        "springgreen", "steelblue", "tan", "teal", "thistle", "tomato", "turquoise", "violet", "wheat", "white",
        "whitesmoke", "yellow", "yellowgreen",
    ]
}
