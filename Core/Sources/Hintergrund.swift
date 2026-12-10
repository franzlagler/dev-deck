import Foundation

/// Background of a slide: a property of its own outside its HTML (ADR 0012).
/// Colors are free; the text colors are chosen by the app, and the contrast is checked at every spot.
public struct Hintergrund: Codable, Equatable, Hashable, Sendable {
    public enum Art: String, Codable, Sendable, CaseIterable {
        case farbe, verlauf, bild
    }

    public enum Richtung: String, Codable, Sendable, CaseIterable {
        case nachUnten = "to-bottom"
        case nachRechts = "to-right"
        case diagonal = "to-bottom-right"
        case kreis = "radial"

        public var name: String {
            let name = switch self {
            case .nachUnten: "Nach unten"
            case .nachRechts: "Nach rechts"
            case .diagonal: "Diagonal"
            case .kreis: "Kreisförmig"
            }
            return Lokalisierung.anzeige(name)
        }
    }

    public enum Darstellung: String, Codable, Sendable, CaseIterable {
        case fuellen = "cover"
        case einpassen = "contain"

        public var name: String { Lokalisierung.anzeige(self == .fuellen ? "Füllen" : "Einpassen") }
    }

    public var art: Art
    /// Colors: one for Farbe, two for Verlauf. Each is a custom color (`#rrggbb`) or a Theme color
    /// as a reference to the token (`var(--color-accent)`) that moves along with the Theme.
    public var farben: [String]
    public var richtung: Richtung
    /// Name of the medium for Bild.
    public var medium: String?
    public var darstellung: Darstellung

    public init(art: Art, farben: [String] = [], richtung: Richtung = .nachUnten, medium: String? = nil,
                darstellung: Darstellung = .fuellen) {
        self.art = art
        self.farben = farben.map { Farbe(css: $0)?.hex ?? $0.trimmingCharacters(in: .whitespaces) }
        self.richtung = richtung
        self.medium = medium
        self.darstellung = darstellung
    }

    public static func farbe(_ farbe: String) -> Hintergrund {
        Hintergrund(art: .farbe, farben: [farbe])
    }

    public static func verlauf(_ von: String, _ bis: String, richtung: Richtung = .nachUnten) -> Hintergrund {
        Hintergrund(art: .verlauf, farben: [von, bis], richtung: richtung)
    }

    public static func bild(_ medium: String, darstellung: Darstellung = .fuellen) -> Hintergrund {
        Hintergrund(art: .bild, medium: medium, darstellung: darstellung)
    }
}

/// Which text colors apply on a custom background.
public enum Schriftfarben: String, Sendable {
    /// Text, secondary text, heading and link as in the Theme.
    case theme
    /// Consistently the text color on accent (`--color-on-accent`).
    case aufAkzent
}

// MARK: - Contrast

extension Hintergrund {
    /// How many samples a gradient gets across the whole surface.
    static let probenProVerlauf = 51

    /// Token name of a reference like `var(--color-accent)`; `nil` for a custom color.
    static func token(in wert: String) -> String? {
        guard wert.hasPrefix("var(--"), wert.hasSuffix(")") else { return nil }
        let name = String(wert.dropFirst(6).dropLast())
        return TokenSchema.token(name)?.art == .farbe ? name : nil
    }

    /// Is the value an opaque color or a reference to a color token?
    static func istGueltig(_ wert: String) -> Bool {
        token(in: wert) != nil || Farbe(css: wert) != nil
    }

    /// The color value, with references resolved in the Theme.
    public static func farbe(_ wert: String, theme: Theme) -> Farbe? {
        token(in: wert).map { Farbe(css: theme.wert($0)) } ?? Farbe(css: wert)
    }

    private var anzahlOk: Bool { farben.count == (art == .verlauf ? 2 : 1) }

    /// Colors at densely distributed spots of the surface, blended in sRGB as in the browser.
    /// Empty for image or invalid colors.
    public func proben(fuer theme: Theme) -> [Farbe] {
        guard art != .bild, anzahlOk else { return [] }
        let farben = farben.compactMap { Self.farbe($0, theme: theme) }
        guard farben.count == self.farben.count else { return [] }
        guard art == .verlauf else { return farben }
        let (a, b) = (farben[0], farben[1])
        return (0..<Self.probenProVerlauf).map { i in
            let t = Double(i) / Double(Self.probenProVerlauf - 1)
            func k(_ x: Int, _ y: Int) -> Int { Int((Double(x) + (Double(y) - Double(x)) * t).rounded()) }
            return Farbe(rot: k(a.rot, b.rot), gruen: k(a.gruen, b.gruen), blau: k(a.blau, b.blau))
        }
    }

    /// Does the surface have only valid colors? An image does not count as a color.
    public var hatGueltigeFarben: Bool { art == .bild || (anzahlOk && farben.allSatisfy(Self.istGueltig)) }

    /// Requirements per text color group: token and minimum contrast.
    private static func anforderungen(_ schrift: Schriftfarben) -> [(String, Double)] {
        switch schrift {
        case .theme: [("color-text", 4.5), ("color-text-muted", 4.5), ("color-link", 4.5), ("color-heading", 3)]
        case .aufAkzent: [("color-on-accent", 4.5)]
        }
    }

    /// How well a group meets the requirements (≥ 1 suffices) and the smallest contrast of the body text.
    private func bewertung(_ schrift: Schriftfarben, _ theme: Theme) -> (erfuellung: Double, kontrast: Double)? {
        let proben = proben(fuer: theme)
        guard !proben.isEmpty else { return nil }
        var erfuellung = Double.infinity
        var kontrast = Double.infinity
        for (token, minimum) in Self.anforderungen(schrift) {
            guard let farbe = Farbe(css: theme.wert(token)) else { return nil }
            let schlechtester = proben.map { farbe.kontrast(zu: $0) }.min()!
            erfuellung = min(erfuellung, schlechtester / minimum)
            if minimum >= 4.5 { kontrast = min(kontrast, schlechtester) }
        }
        return (erfuellung, kontrast)
    }

    private func besteGruppe(_ theme: Theme) -> (schrift: Schriftfarben, erfuellung: Double, kontrast: Double)? {
        [Schriftfarben.theme, .aufAkzent]
            .compactMap { s in bewertung(s, theme).map { (s, $0.erfuellung, $0.kontrast) } }
            .max { $0.erfuellung < $1.erfuellung }
    }

    /// The text colors with the better contrast; `nil` if no group suffices everywhere (or for an image).
    public func schriftfarben(fuer theme: Theme) -> Schriftfarben? {
        guard let beste = besteGruppe(theme), beste.erfuellung >= 1 else { return nil }
        return beste.schrift
    }

    /// The text color group with the better contrast – even if it does not suffice everywhere.
    func besteSchriftfarben(fuer theme: Theme) -> Schriftfarben? {
        besteGruppe(theme)?.schrift
    }

    /// Smallest contrast of the body text with the better text color group – even if it does not suffice.
    public func kontrast(fuer theme: Theme) -> Double? {
        besteGruppe(theme)?.kontrast
    }

    /// Does the accent color suffice as a text color everywhere on the background?
    func akzentReicht(_ theme: Theme) -> Bool {
        guard let akzent = Farbe(css: theme.wert("color-accent")) else { return false }
        return proben(fuer: theme).allSatisfy { akzent.kontrast(zu: $0) >= 4.5 }
    }
}

// MARK: - CSS and HTML

extension Hintergrund {
    /// CSS value for `background`; `nil` for an image or invalid colors.
    public var cssWert: String? { cssWert(farben) }

    /// CSS value with resolved references – for the slide that redefines text tokens.
    func cssWert(aufgeloest theme: Theme) -> String? {
        cssWert(farben.map { Self.farbe($0, theme: theme)?.hex ?? $0 })
    }

    private func cssWert(_ farben: [String]) -> String? {
        guard art != .bild, hatGueltigeFarben else { return nil }
        guard art == .verlauf else { return farben[0] }
        let stopps = farben.joined(separator: ", ")
        return switch richtung {
        case .nachUnten: "linear-gradient(to bottom, \(stopps))"
        case .nachRechts: "linear-gradient(to right, \(stopps))"
        case .diagonal: "linear-gradient(to bottom right, \(stopps))"
        case .kreis: "radial-gradient(circle, \(stopps))"
        }
    }

    /// Source of the image: reference into the deck, or an embedded sample image (`data:`) for previews.
    var bildQuelle: String? {
        guard art == .bild, let medium, !medium.isEmpty else { return nil }
        return medium.hasPrefix("data:") ? medium : Deck.verweis(aufMedium: medium)
    }

    /// The decorative `<img>` of the background image, as the scaffold inserts it.
    public var bildHTML: String? {
        bildQuelle.map { quelle in
            let klasse = darstellung == .einpassen ? "background contain" : "background"
            return #"<img class="\#(klasse)" src="\#(FolienGeruest.maskiert(quelle))" alt="">"#
        }
    }

    /// Attributes of the `<section>` through which the CSS addresses the slide: `data-background` for the slide's own CSS,
    /// `data-image-plain` for a background image without veil (ADR 0029).
    /// `data-format` for slides with overrides of the Gestaltung (ADR 0054); scopes their rules in the export to the slide.
    static func formatAttribut(fuer slide: Slide, nummer: Int) -> String {
        slide.wirksamesFormat.isEmpty ? "" : #" data-format="\#(nummer)""#
    }

    static func attribut(fuer slide: Slide, nummer: Int, in deck: Deck) -> String {
        var attribut = ""
        if slide.hintergrund?.cssWert != nil || deck.textfarbeAufBild(fuer: slide) != nil {
            attribut += #" data-background="\#(nummer)""#
        }
        if deck.bilddaten(fuer: slide) != nil, !deck.theme.bildAbgeschwaecht(fuer: slide) { attribut += " data-image-plain" }
        return attribut
    }

    /// CSS for color, gradient and text color on image of all slides of a deck.
    public static func css(fuer deck: Deck) -> String {
        deck.slides.enumerated()
            .map { css(fuer: $1, nummer: $0 + 1, in: deck) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    /// CSS of a slide: color and gradient, or, for an unchanged image, the text color on the image (ADR 0029).
    static func css(fuer slide: Slide, nummer: Int, in deck: Deck) -> String {
        let theme = deck.theme
        if let farbe = deck.textfarbeAufBild(fuer: slide) {
            let p = #"section[data-background="\#(nummer)"]"#
            let textTokens = ["color-text", "color-text-muted", "color-heading", "color-link", "color-border"]
            let original = textTokens.map { "--\($0): \(theme.wert($0));" }.joined(separator: " ")
            return [
                "\(p) { \(textTokens.map { "--\($0): \(farbe);" }.joined(separator: " ")) }",
                // Title, subtitle and kicker in this one color; boxes keep their colors.
                "\(p) :is(.title-slide, .section, .statement) :is(h2, p):not(.box *) { color: \(farbe); }",
                "\(p) :is(.box, \(Klassen.kastenListenSelektor) > li, .hierarchy .node, .matrix td, pre, th, :not(pre) > code, :is(.callout-info, .callout-success, .callout-warning, .callout-error)) { \(original) }",
            ].joined(separator: "\n")
        }
        guard let h = slide.hintergrund, let wert = h.cssWert(aufgeloest: theme) else { return "" }
        let p = #"section[data-background="\#(nummer)"]"#
        let schrift = h.schriftfarben(fuer: theme) ?? .theme
        var zeilen: [String] = []
        // Borders and arrows change as well, otherwise they would be dark on a dark background.
        let textTokens = ["color-text", "color-text-muted", "color-heading", "color-link", "color-border"]
        if schrift == .aufAkzent {
            let auf = theme.wert("color-on-accent")
            zeilen.append("\(p) { background: \(wert); \(textTokens.map { "--\($0): \(auf);" }.joined(separator: " ")) }")
            // Surfaces on the slide keep their checked Theme colors.
            let original = textTokens.map { "--\($0): \(theme.wert($0));" }.joined(separator: " ")
            zeilen.append("\(p) :is(.box, \(Klassen.kastenListenSelektor) > li, .hierarchy .node, .matrix td, pre, th, :not(pre) > code, :is(.callout-info, .callout-success, .callout-warning, .callout-error)) { \(original) }")
            zeilen.append("\(p) :is(th, :not(pre) > code) { color: var(--color-text); }")
        } else {
            zeilen.append("\(p) { background: \(wert); }")
        }

        // Titelfolie, Section and Statement become transparent and take on the chosen text colors.
        let g = theme.gestaltung
        let akzent = schrift == .theme && h.akzentReicht(theme)
        func farbe(_ wahl: String, _ standard: String) -> String {
            switch wahl {
            case "accent": akzent ? "color-accent" : "color-text-muted"
            case "text": "color-text"
            case "muted": "color-text-muted"
            case "heading": "color-heading"
            default: standard
            }
        }
        let vorlagen = "\(p) > :is(.title-slide, .section, .statement)"
        zeilen.append("\(vorlagen) { background: transparent; color: var(--color-text); }")
        zeilen.append("\(vorlagen) h2 { color: var(--color-heading); }")
        zeilen.append("\(vorlagen) p { color: var(--color-text-muted); }")
        zeilen.append("\(p) hgroup > p { color: var(--color-text-muted); }")
        zeilen.append("\(vorlagen) hgroup > p { color: var(--\(farbe(g("subtitle-color"), "color-text-muted"))); }")
        zeilen.append("\(p) > .section > p:first-child { color: var(--\(farbe(g("section-kicker-color"), "color-text"))); }")
        zeilen.append("\(p) .agenda > li::before { color: var(--\(farbe(g("agenda-number-color"), "color-heading"))); }")
        return zeilen.map { "  " + $0 }.joined(separator: "\n")
    }

    /// Takes over a `<img class="background">` from the HTML of older decks as a property and removes it.
    static func uebernimm(aus html: String) -> (html: String, hintergrund: Hintergrund?) {
        let bilder = HTMLFragment(html).elemente("img")
            .filter { ($0.attribut("class") ?? "").split(separator: " ").contains("background") }
        guard let erstes = bilder.first else { return (html, nil) }
        let ohne = html.replacing(/<img\b[^>]*\bclass="[^"]*\bbackground\b[^"]*"[^>]*>\n?/, with: "")
        let medium = erstes.attribut("src").flatMap(Verweispruefung.mediumName(aus:))
        return (ohne, medium.map { .bild($0) })
    }
}

// MARK: - Slide and deck

extension Slide {
    /// Name of the medium set as the background image.
    public var hintergrundMedium: String? {
        hintergrund?.art == .bild ? hintergrund?.medium : nil
    }
}

extension Deck {
    /// Sets or removes (`nil`) the background of a slide. The HTML remains untouched.
    public mutating func setzeHintergrund(_ hintergrund: Hintergrund?, fuer id: Slide.ID) {
        guard let index = slides.firstIndex(where: { $0.id == id }) else { return }
        slides[index].hintergrund = hintergrund
    }
}

// MARK: - Suggestions

/// A Theme color as a suggestion for Farbe and Verlauf.
public struct Farbvorschlag: Equatable, Hashable, Sendable {
    public let name: String
    /// Stored value: reference to the token, e.g. `var(--color-accent)`.
    public let wert: String
    /// Resolved value in the Theme, for display.
    public let hex: String

    public init(name: String, wert: String, hex: String) {
        self.name = name
        self.wert = wert
        self.hex = hex
    }
}

extension Hintergrund {
    private static let vorschlagsTokens = [("Hintergrund", "color-background"), ("Fläche", "color-surface"),
                                           ("Akzent", "color-accent"), ("Überschrift", "color-heading"), ("Text", "color-text")]

    /// The colors of the Theme as suggestions; equal values only once, with combined names.
    public static func vorschlaege(fuer theme: Theme) -> [Farbvorschlag] {
        var ergebnis: [(namen: [String], token: String, hex: String)] = []
        for (name, token) in vorschlagsTokens {
            guard let hex = Farbe(css: theme.wert(token))?.hex else { continue }
            if let i = ergebnis.firstIndex(where: { $0.hex == hex }) {
                ergebnis[i].namen.append(name)
            } else {
                ergebnis.append(([name], token, hex))
            }
        }
        return ergebnis.map { Farbvorschlag(name: $0.namen.map(Lokalisierung.anzeige).joined(separator: ", "), wert: "var(--\($0.token))", hex: $0.hex) }
    }

    /// Readable name of a color value: the name of the Theme color or the hex value.
    public static func name(von wert: String, theme: Theme) -> String {
        guard let token = token(in: wert) else { return wert }
        return vorschlagsTokens.first { $0.1 == token }.map { Lokalisierung.anzeige($0.0) } ?? token
    }

    /// Placeholder image for editing: gray with an image symbol, never in presentation or export.
    static let platzhalterbild = "data:image/svg+xml;charset=utf-8,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 160 90' preserveAspectRatio='xMidYMid slice'%3E%3Crect width='160' height='90' fill='%23d9dce1'/%3E%3Cg fill='none' stroke='%239aa0a9' stroke-width='2.5' stroke-linejoin='round'%3E%3Crect x='62' y='30' width='36' height='30' rx='3'/%3E%3Cpath d='M62 54l10-10 8 8 6-6 12 12'/%3E%3C/g%3E%3Ccircle cx='89' cy='38' r='3' fill='%239aa0a9'/%3E%3C/svg%3E"

    static var platzhalterHTML: String {
        #"<img class="background placeholder" src="\#(platzhalterbild)" alt="">"#
    }
}

// MARK: - Theme

/// A contrast problem of a custom background in the Theme.
public struct HintergrundProblem: Equatable, Sendable {
    /// Area in the Theme editor, e.g. „Titelfolie“.
    public let bereich: String
    public let meldung: String
}

extension Theme {
    static let vorlagenHintergruende = [("title", "Titelfolie", "title-slide"), ("section", "Section", "section"),
                                        ("statement", "Statement", "statement"), ("agenda", "Agenda", "agenda")]

    /// Earlier selections that now count as a color with the corresponding token.
    private static let fruehereFarben: Set<String> = ["background", "surface", "accent"]

    /// Theme color that a Vorlage has without its own specification.
    private static let standardFarben = ["title-background": "color-background", "section-background": "color-accent",
                                         "statement-background": "color-background", "agenda-background": "color-background"]

    /// Selected fill of a Vorlage: `color`, `gradient` or `image`; earlier values count as `color`.
    public func hintergrundWahl(_ option: String) -> String {
        if let roh = gestaltungswerte[option], Self.fruehereFarben.contains(roh) { return "color" }
        // An image in the Theme exists only for Titelfolie and Section; earlier choices for Statement and Agenda count as color.
        if ["statement-background", "agenda-background"].contains(option), gestaltung(option) == "image" { return "color" }
        return gestaltung(option)
    }

    /// Color or gradient of a Vorlage; `nil` for an image.
    public func eigenerHintergrund(_ option: String) -> Hintergrund? {
        switch hintergrundWahl(option) {
        case "color":
            if let h = hintergruende[option], h.art == .farbe { return h }
            if let roh = gestaltungswerte[option], Self.fruehereFarben.contains(roh) { return .farbe("var(--color-\(roh))") }
            return .farbe("var(--\(Self.standardFarben[option] ?? "color-background"))")
        case "gradient":
            if let h = hintergruende[option], h.art == .verlauf { return h }
            return .verlauf("var(--color-heading)", "var(--color-accent)")
        default:
            return nil
        }
    }

    /// Contrast problems of the colors and gradients that are not already checked as a token pair (rule „Kontrast im Theme“).
    public var hintergrundProbleme: [HintergrundProblem] {
        var probleme: [HintergrundProblem] = []
        for (praefix, bereich, _) in Self.vorlagenHintergruende {
            guard let h = Gestaltung.Flaeche.von(self, praefix).eigener else { continue }
            if !h.hatGueltigeFarben {
                probleme.append(.init(bereich: bereich, meldung: L("Der Hintergrund hat eine ungültige Farbe.")))
                continue
            }
            if h.schriftfarben(fuer: self) == nil {
                let bestenfalls = h.kontrast(fuer: self).map { String(format: "%.2f", $0) } ?? "–"
                // No value for a gradient: the app only sees samples, not every spot.
                probleme.append(.init(bereich: bereich, meldung: h.art == .verlauf
                    ? L("Der Text ist auf dem Verlauf womöglich nicht überall lesbar. Prüfe selbst, ob er gut lesbar ist, oder wähle hellere oder dunklere Farben.")
                    : L("Auf dem Hintergrund erreicht keine Schriftfarbe genug Kontrast (bestenfalls \(bestenfalls) : 1, nötig 4,5 : 1).")))
            }
            if praefix == "section", gestaltung("section-kicker-color") == "accent", !h.akzentReicht(self) {
                probleme.append(.init(bereich: bereich, meldung: L("Die Dachzeile in Akzentfarbe hat auf dem Hintergrund zu wenig Kontrast (nötig 4,5 : 1).")))
            }
            if praefix == "title", gestaltung("subtitle-color") == "accent", !h.akzentReicht(self) {
                probleme.append(.init(bereich: bereich, meldung: L("Der Untertitel in Akzentfarbe hat auf dem Hintergrund zu wenig Kontrast (nötig 4,5 : 1).")))
            }
        }
        return probleme
    }

    /// Option of the Vorlage on which the slide sits: `title-background`, `section-background`, `statement-background`
    /// or, for ordinary slides, `split-` (slides with `columns`), `agenda-` or `content-background-image` (ADR 0015).
    private func hintergrundOption(fuer slide: Slide) -> (option: String, bereich: String) {
        let art = slide.wirksameFolienart
        if let vorlage = Self.vorlagenHintergruende.first(where: { $0.2 == art.klasse }) {
            return ("\(vorlage.0)-background", vorlage.1)
        }
        if art == .agenda { return ("agenda-background", "Agenda") }
        let klassen = Set(HTMLFragment(slide.html).alleElemente.flatMap { ($0.attribut("class") ?? "").split(separator: " ").map(String.init) })
        if !klassen.isDisjoint(with: Klassen.spaltenKlassen) { return ("split-background-image", "Zwei Spalten") }
        if klassen.contains("agenda") { return ("agenda-background", "Agenda") }
        return ("content-background-image", "Titel + Inhalt")
    }

    /// Area whose Theme image a slide without its own background shows – provided the Theme has chosen „Bild“
    /// there and stored an image (ADR 0028).
    public func themeBild(fuer slide: Slide) -> String? {
        let option = hintergrundOption(fuer: slide).option
        return hintergrundWahl(option) == "image" && bilder[option] != nil ? option : nil
    }

    /// Prefix of the image settings of an area, e.g. `title` or `content` (ADR 0029).
    func bildPraefix(fuer slide: Slide) -> String {
        let option = hintergrundOption(fuer: slide).option
        return String(option.prefix { $0 != "-" })
    }

    /// Whether the veil lies over the background image: choice of the slide, otherwise of the Theme (ADR 0029).
    public func bildAbgeschwaecht(fuer slide: Slide) -> Bool {
        slide.bildAbschwaechen ?? (gestaltung("\(bildPraefix(fuer: slide))-image-soften") != "off")
    }

    /// Text color on unchanged image: choice of the slide, otherwise of the Theme.
    public func bildTextfarbe(fuer slide: Slide) -> BildTextfarbe {
        slide.bildTextfarbe ?? BildTextfarbe(rawValue: gestaltung("\(bildPraefix(fuer: slide))-image-color")) ?? .automatisch
    }

    /// The lighter and the darker of text and background color.
    public var hellUndDunkel: (hell: String, dunkel: String) {
        let (a, b) = (wert("color-text"), wert("color-background"))
        let la = Farbe(css: a)?.leuchtdichte ?? 0, lb = Farbe(css: b)?.leuchtdichte ?? 1
        return la >= lb ? (a, b) : (b, a)
    }

    /// Does the Theme provide a background image for the Vorlage of this slide?
    public func siehtBildVor(fuer slide: Slide) -> Bool {
        hintergrundWahl(hintergrundOption(fuer: slide).option) == "image"
    }

    /// What the Theme specifies as the background for this slide, e.g. „Titelfolie: Verlauf“.
    public func hintergrundName(fuer slide: Slide) -> String {
        let (option, bereich) = hintergrundOption(fuer: slide)
        if option.hasSuffix("-background-image"), hintergrundWahl(option) != "image" {
            return L("Farbe \(Hintergrund.name(von: "var(--color-background)", theme: self))")
        }
        let name: String = switch hintergrundWahl(option) {
        case "gradient": L("Verlauf")
        case "image": L("Bild")
        default: L("Farbe \(eigenerHintergrund(option).map { Hintergrund.name(von: $0.farben.first ?? "", theme: self) } ?? "")")
        }
        return "\(GestaltungsSchema.bereichName(bereich)): \(name)"
    }
}

// MARK: - Text on background image (ADR 0029)

extension Deck {
    /// The background image of a slide: its own or – without its own background – that of the Theme.
    public func bilddaten(fuer slide: Slide) -> Data? {
        if let h = slide.hintergrund {
            guard h.art == .bild, let medium = h.medium else { return nil }
            return medien[medium]
        }
        return theme.themeBild(fuer: slide).flatMap { theme.bilder[$0] }
    }

    /// Area in which the text sits (fractions, y from the top): from alignment and position of the Vorlage; for content slides
    /// the whole image. Generously sized.
    func textbereich(fuer slide: Slide) -> (x0: Double, y0: Double, x1: Double, y1: Double) {
        guard let praefix = ["titelfolie": "title", "section": "section", "statement": "statement"][slide.wirksameFolienart.rawValue]
        else { return (0, 0, 1, 1) }
        let (x0, x1) = theme.gestaltung("\(praefix)-align") == "start" ? (0.0, 0.8) : (0.1, 0.9)
        let senkrecht = praefix == "statement" ? "middle" : theme.gestaltung("\(praefix)-valign")
        let (y0, y1) = switch senkrecht {
        case "top": (0.0, 0.55)
        case "bottom": (0.45, 1.0)
        default: (0.2, 0.8)
        }
        return (x0, y0, x1, y1)
    }

    /// Grid of the image and the part of it visible on the slide in the text area (fractions 0…1 in the image).
    /// What is visible on the slide is checked: with „Füllen“ the slide shows only a central crop.
    private func bildImTextbereich(fuer slide: Slide) -> (raster: BildRaster, x0: Double, y0: Double, x1: Double, y1: Double)? {
        guard let daten = bilddaten(fuer: slide), let raster = BildAnalyse.raster(daten) else { return nil }
        let b = textbereich(fuer: slide)
        let einpassen = slide.hintergrund?.darstellung == .einpassen
        let bild = Double(raster.breite) / Double(raster.hoehe)
        let folie = Double(FolienGeruest.breite) / Double(FolienGeruest.hoehe)
        // Slide coordinate → image coordinate per axis: fraction that the image occupies or shows on the slide.
        func achse(_ v: Double, anteil: Double, einpassen: Bool) -> Double {
            einpassen ? min(1, max(0, (v - (1 - anteil) / 2) / anteil)) : 0.5 + (v - 0.5) * anteil
        }
        var (x0, x1, y0, y1) = (b.x0, b.x1, b.y0, b.y1)
        if bild < folie {
            let anteil = bild / folie
            if einpassen { (x0, x1) = (achse(x0, anteil: anteil, einpassen: true), achse(x1, anteil: anteil, einpassen: true)) }
            else { (y0, y1) = (achse(y0, anteil: anteil, einpassen: false), achse(y1, anteil: anteil, einpassen: false)) }
        } else if bild > folie {
            let anteil = folie / bild
            if einpassen { (y0, y1) = (achse(y0, anteil: anteil, einpassen: true), achse(y1, anteil: anteil, einpassen: true)) }
            else { (x0, x1) = (achse(x0, anteil: anteil, einpassen: false), achse(x1, anteil: anteil, einpassen: false)) }
        }
        return (raster, x0, y0, x1, y1)
    }

    /// Worst contrast of a color against the image in the text area; `nil` without a readable image.
    public func kontrastAufBild(fuer slide: Slide, farbe: String) -> Double? {
        guard let f = Farbe(css: farbe), let a = bildImTextbereich(fuer: slide) else { return nil }
        return a.raster.schlechtesterKontrast(f, x0: a.x0, y0: a.y0, x1: a.x1, y1: a.y1)
    }

    /// Fraction of the text area on which a color reaches at least 4.5 : 1; `nil` without a readable image.
    func lesbarerAnteilAufBild(fuer slide: Slide, farbe: String) -> Double? {
        guard let f = Farbe(css: farbe), let a = bildImTextbereich(fuer: slide) else { return nil }
        return a.raster.lesbarerAnteil(f, x0: a.x0, y0: a.y0, x1: a.x1, y1: a.y1)
    }

    /// Text color on unchanged image; `nil` if the slide has no image or it is weakened.
    public func textfarbeAufBild(fuer slide: Slide) -> String? {
        guard bilddaten(fuer: slide) != nil, !theme.bildAbgeschwaecht(fuer: slide) else { return nil }
        let (hell, dunkel) = theme.hellUndDunkel
        switch theme.bildTextfarbe(fuer: slide) {
        case .hell: return hell
        case .dunkel: return dunkel
        case .automatisch:
            // The color that is readable on the larger part of the image. With an equal fraction (e.g. a calm image on which
            // both reach fully or not at all), the worst point decides.
            let a = (hell: lesbarerAnteilAufBild(fuer: slide, farbe: hell) ?? 0, dunkel: lesbarerAnteilAufBild(fuer: slide, farbe: dunkel) ?? 0)
            if abs(a.hell - a.dunkel) > 0.005 { return a.hell > a.dunkel ? hell : dunkel }
            let k = (hell: kontrastAufBild(fuer: slide, farbe: hell) ?? 0, dunkel: kontrastAufBild(fuer: slide, farbe: dunkel) ?? 0)
            return k.hell > k.dunkel ? hell : dunkel
        }
    }
}

