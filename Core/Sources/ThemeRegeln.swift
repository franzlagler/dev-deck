import Foundation

/// Rule „Kontrast im Theme“: the color Tokens of the Theme keep their minimum contrast (WCAG 1.4.3).
/// In version 1 only the Theme is checked; together with the rule „Farben aus dem Theme“ this holds for every slide.
struct KontrastRegel: Regel {
    let id = RegelID.kontrast

    func pruefeDeck(_ deck: Deck) -> [Befund] {
        paarBefunde(deck) + deck.theme.hintergrundProbleme.map {
            Befund(regel: id, slideID: nil, meldung: "Theme: \(GestaltungsSchema.bereichName($0.bereich)): \($0.meldung)")
        }
    }

    private func paarBefunde(_ deck: Deck) -> [Befund] {
        deck.theme.kontrastpaare.compactMap { paar in
            guard let vorne = Farbe(css: deck.theme.wert(paar.vordergrund)),
                  let hinten = Farbe(css: deck.theme.wert(paar.hintergrund)) else { return nil }
            let kontrast = vorne.kontrast(zu: hinten)
            guard kontrast < paar.minimum else { return nil }
            let ist = String(format: "%.2f", kontrast)
            let soll = paar.minimum == paar.minimum.rounded() ? String(Int(paar.minimum)) : String(paar.minimum)
            return Befund(regel: id, slideID: nil,
                          meldung: L("Theme: \(TokenSchema.titelText(paar.vordergrund)) auf \(TokenSchema.titelText(paar.hintergrund)) hat nur \(ist) : 1 Kontrast, nötig sind \(soll) : 1.")
                            + (paar.grundText.map { L(" (Gestaltung: \($0))") } ?? ""))
        }
    }
}

/// Rule „Farben aus dem Theme“: colors in slides preferably come from Theme Tokens so that the Theme's contrast check holds for the
/// whole slide. Fixed colors are a hint (ADR 0040). Checked are CSS (blocks and style attributes) and color attributes in inline SVG;
/// media (image files) are not.
struct TokenFarbenRegel: Regel {
    let id = RegelID.tokenFarben

    func pruefe(_ slide: Slide) -> [Befund] {
        let fragment = HTMLFragment(slide.html)
        var gefunden: [String] = []

        for block in fragment.elemente("style") {
            gefunden += Self.farbliterale(inCSS: block.text)
        }
        for element in fragment.alleElemente {
            if let stil = element.attribut("style") {
                gefunden += Self.farbliterale(inCSS: "x{\(stil)}")
            }
            for attribut in Self.svgFarbattribute {
                if let wert = element.attribut(attribut) {
                    gefunden += Self.literale(inWert: wert, farbEigenschaft: true)
                }
            }
            if element.name == "font", let wert = element.attribut("color") {
                gefunden.append(wert)
            }
        }

        // Fixed colors are a hint, never a violation (ADR 0040): the app cannot secure their contrast.
        guard !gefunden.isEmpty else { return [] }
        let beispiele = Array(Set(gefunden)).sorted().prefix(3).map { "„\($0)“" }.joined(separator: ", ")
        return [befund(slide, L("Feste Farben in der Slide (\(beispiele)). Ihren Kontrast kann die App nicht sichern. Besser sind Farben aus dem Theme: Klassen wie muted oder box und <mark> zum Hervorheben."), stufe: .zuPruefen)]
    }

    // MARK: Detection

    static let svgFarbattribute = ["fill", "stroke", "stop-color", "flood-color", "lighting-color", "color"]

    private static let erlaubteSchluesselwoerter: Set<String> = [
        "transparent", "currentcolor", "inherit", "initial", "unset", "revert", "revert-layer", "none",
    ]

    /// Color literals in declarations of a CSS text.
    static func farbliterale(inCSS css: String) -> [String] {
        let bereinigt = entferneKommentareTexteUndURLs(css)
        var ergebnis: [String] = []
        for treffer in bereinigt.matches(of: /([-\w]+)\s*:\s*([^;{}]+)/) {
            let eigenschaft = String(treffer.1).lowercased()
            let istFarbe = eigenschaft.hasPrefix("--") || eigenschaft.contains("color")
                || farbEigenschaften.contains(where: { eigenschaft.hasPrefix($0) })
            ergebnis += literale(inWert: String(treffer.2), farbEigenschaft: istFarbe)
        }
        return ergebnis
    }

    /// Color literals in a single value. Names like „red“ count only for color properties.
    static func literale(inWert wert: String, farbEigenschaft: Bool) -> [String] {
        var ergebnis: [String] = []
        for treffer in wert.matches(of: /#[0-9a-fA-F]{3,8}\b/) {
            ergebnis.append(String(treffer.0))
        }
        for treffer in wert.matches(of: /(?i)\b(rgba?|hsla?|hwb|lab|lch|oklab|oklch|color|color-mix|light-dark)\s*\(/) {
            ergebnis.append(String(treffer.1).lowercased() + "(…)")
        }
        if farbEigenschaft {
            for wort in wert.lowercased().split(whereSeparator: { !$0.isLetter }) {
                let w = String(wort)
                if benannteFarben.contains(w), !erlaubteSchluesselwoerter.contains(w) { ergebnis.append(w) }
            }
        }
        return ergebnis
    }

    private static func entferneKommentareTexteUndURLs(_ css: String) -> String {
        css.replacing(/\/\*[\s\S]*?\*\//, with: " ")
            .replacing(/(?i)url\([^)]*\)/, with: "url()")
            .replacing(/"[^"]*"|'[^']*'/, with: "\"\"")
    }

    private static let farbEigenschaften = [
        "background", "border", "outline", "fill", "stroke", "box-shadow", "text-shadow",
        "text-decoration", "column-rule", "caret", "accent", "scrollbar",
    ]

    /// CSS color names (CSS Color Module Level 4).
    static let benannteFarben: Set<String> = [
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
