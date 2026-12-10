import Foundation

/// A Gestaltungsoption: a selection from a few possibilities with which a Theme defines the appearance of a Vorlage
/// or a Baustein. Tokens only, no CSS of its own (ADR 0009).
public struct DesignOption: Equatable, Sendable {
    public struct Choice: Equatable, Sendable {
        public let value: String
        public let name: String
        /// Name in the app language.
        public var title: String { Localization.display(name) }
    }

    /// Key in the Theme, e.g. `section-background`.
    public let name: String
    /// Group in the Theme editor, e.g. „Section“.
    public let range: String
    /// Label in the Theme editor, e.g. „Hintergrund“.
    public let label: String
    /// Caption in the app language.
    public var title: String { Localization.display(label) }
    public let selection: [Choice]
    public let defaultValue: String
    /// For free character input instead of a selection: at most this many characters (styling only, not read aloud).
    public var maxCharacter: Int? = nil
    /// Fixed (ADR 0047): free slides have no layout options in the Theme. The value is always the default value,
    /// stored values of older Themes are ignored, and the Theme editor does not show the option.
    public var fixed: Bool = false

    /// Setting for the background image of an area (weaken image, text color on image, ADR 0029): appears in the
    /// Theme editor next to the image, not as a row of its own.
    public var isImageSetting: Bool { name.hasSuffix("-image-soften") || name.hasSuffix("-image-color") }

    /// Validates a freely entered value; `nil` if it is unusable.
    func validCharacter(_ value: String) -> String? {
        guard let maxCharacter else { return nil }
        let w = value.trimmingCharacters(in: .whitespaces)
        // `{n}` is the placeholder for the number; other curly braces are not allowed.
        let withoutPlaceholder = w.replacingOccurrences(of: "{n}", with: "")
        guard (1...maxCharacter).contains(w.count),
              !withoutPlaceholder.contains(where: { "\"\\{}<>;'".contains($0) || $0.isNewline }) else { return nil }
        return w
    }
}

/// The Gestaltungsoptionen fixed by the app. A new option is a new entry here
/// together with its CSS and its contrast pairs in `Gestaltung`.
public enum DesignSchema {
    private static func w(_ value: String, _ name: String) -> DesignOption.Choice { .init(value: value, name: name) }

    private static let background = [w("color", "Farbe"), w("gradient", "Verlauf"), w("image", "Bild")]
    /// Color and gradient exist for every slide type, an image only for Titelfolie and Section.
    private static let backgroundWithoutImage = [w("color", "Farbe"), w("gradient", "Verlauf")]
    private static let horizontal = [w("start", "Links"), w("center", "Mittig")]
    private static let vertical = [w("top", "Oben"), w("middle", "Mitte"), w("bottom", "Unten")]
    /// Title sizes as steps of the type scale (ADR 0018).
    private static let size = [SizeStep.xxl, .xxxl, .xxxxl].map { w($0.rawValue, $0.display) }
    /// Content Vorlagen: image with veil over the whole slide (ADR 0015).
    private static let withoutImage = [w("none", "Ohne"), w("image", "Bild")]

    /// Weight of the title: „theme“ takes the weight of the headings from the Theme.
    private static let strength = [w("theme", "Wie im Theme"), w("400", "Normal"), w("500", "Mittel"), w("600", "Halbfett"),
                                  w("700", "Fett"), w("800", "Extrafett")]

    public static let options: [DesignOption] = [
        .init(name: "title-background", range: "Titelfolie", label: "Hintergrund", selection: background, defaultValue: "color"),
        .init(name: "title-align", range: "Titelfolie", label: "Ausrichtung", selection: horizontal, defaultValue: "center"),
        .init(name: "title-valign", range: "Titelfolie", label: "Vertikale Lage", selection: vertical, defaultValue: "middle"),
        .init(name: "title-size", range: "Titelfolie", label: "Titelgröße", selection: size, defaultValue: "3xl"),
        .init(name: "title-weight", range: "Titelfolie", label: "Stärke des Titels", selection: strength, defaultValue: "theme"),

        // Free slides (Title + Content, Two Columns): fixed, no area in the Theme editor (ADR 0047).
        .init(name: "content-title-align", range: "Titel + Inhalt", label: "Ausrichtung des Titels", selection: horizontal, defaultValue: "start", fixed: true),
        .init(name: "content-title-size", range: "Titel + Inhalt", label: "Titelgröße", selection: size, defaultValue: "2xl", fixed: true),
        .init(name: "content-background-image", range: "Titel + Inhalt", label: "Hintergrundbild", selection: withoutImage, defaultValue: "none", fixed: true),
        .init(name: "nested-lists", range: "Titel + Inhalt", label: "Verschachtelte Listen",
              selection: [w("same", "Gleich groß"), w("smaller", "Kleiner je Ebene")], defaultValue: "smaller", fixed: true),
        .init(name: "split-gap", range: "Zwei Spalten", label: "Abstand", selection: [w("narrow", "Eng"), w("normal", "Normal"), w("wide", "Weit")], defaultValue: "normal", fixed: true),
        .init(name: "split-background-image", range: "Zwei Spalten", label: "Hintergrundbild", selection: withoutImage, defaultValue: "none", fixed: true),
        // The subtitle of the Titelfolie is framed: its color is chosen by the Theme.
        .init(name: "subtitle-color", range: "Titelfolie", label: "Farbe des Untertitels",
              selection: [w("muted", "Nebentext"), w("text", "Text"), w("accent", "Akzent")], defaultValue: "muted"),
        .init(name: "subtitle-font", range: "Titelfolie", label: "Schrift des Untertitels",
              selection: [w("text", "Textschrift"), w("heading", "Überschriftenschrift"), w("code", "Code-Schrift")], defaultValue: "text"),

        .init(name: "section-background", range: "Section", label: "Hintergrund", selection: background, defaultValue: "color"),
        .init(name: "section-align", range: "Section", label: "Ausrichtung", selection: horizontal, defaultValue: "start"),
        .init(name: "section-valign", range: "Section", label: "Vertikale Lage", selection: vertical, defaultValue: "middle"),
        .init(name: "section-size", range: "Section", label: "Titelgröße", selection: size, defaultValue: "3xl"),
        .init(name: "section-weight", range: "Section", label: "Stärke des Titels", selection: strength, defaultValue: "theme"),
        .init(name: "section-kicker-color", range: "Section", label: "Farbe der Dachzeile",
              selection: [w("text", "Text"), w("muted", "Nebentext"), w("accent", "Akzent")], defaultValue: "text"),
        .init(name: "section-kicker-font", range: "Section", label: "Schrift der Dachzeile",
              selection: [w("text", "Textschrift"), w("code", "Code-Schrift")], defaultValue: "text"),

        .init(name: "statement-background", range: "Statement", label: "Hintergrund", selection: backgroundWithoutImage, defaultValue: "color"),
        .init(name: "statement-align", range: "Statement", label: "Ausrichtung", selection: horizontal, defaultValue: "center"),
        .init(name: "statement-size", range: "Statement", label: "Titelgröße", selection: size, defaultValue: "3xl"),

        .init(name: "agenda-direction", range: "Agenda", label: "Richtung",
              selection: [w("vertical", "Senkrecht"), w("horizontal", "Waagerecht")], defaultValue: "vertical"),
        // Only for direction „Waagerecht“: the number is to the left of title and subtitle, or above them.
        .init(name: "agenda-horizontal-layout", range: "Agenda", label: "Aufbau",
              selection: [w("side", "Zahl links"), w("top", "Zahl oben")], defaultValue: "side"),
        // Only for direction „Waagerecht“: each entry as wide as its text, or all as wide as the longest.
        .init(name: "agenda-horizontal-width", range: "Agenda", label: "Breite",
              selection: [w("content", "Nach Inhalt"), w("equal", "Gleich breit")], defaultValue: "content"),
        .init(name: "agenda-numbers", range: "Agenda", label: "Zählweise",
              selection: [w("decimal", "1."), w("leading-zero", "01"), w("alpha", "A."), w("dash", "–"),
                        w("custom", "Eigenes Format")], defaultValue: "decimal"),
        // Custom format: {n} stands for the number, e.g. „No. {n}“ or „// {n}“; without {n} a fixed character.
        .init(name: "agenda-marker", range: "Agenda", label: "Eigenes Format", selection: [], defaultValue: "→", maxCharacter: 12),
        .init(name: "agenda-number-size", range: "Agenda", label: "Größe",
              selection: [w("sm", "Sm"), w("md", "Md"), w("lg", "Lg"), w("xl", "XL")], defaultValue: "lg"),
        .init(name: "agenda-number-color", range: "Agenda", label: "Farbe",
              selection: [w("heading", "Überschrift"), w("text", "Text"), w("muted", "Nebentext"), w("accent", "Akzent")],
              defaultValue: "heading"),
        .init(name: "agenda-number-font", range: "Agenda", label: "Schrift",
              selection: [w("text", "Textschrift"), w("heading", "Überschriftenschrift"), w("code", "Code-Schrift")], defaultValue: "text"),
        .init(name: "agenda-background", range: "Agenda", label: "Hintergrund", selection: backgroundWithoutImage, defaultValue: "color"),

        .init(name: "chart-grid", range: "Diagramme", label: "Hilfslinien",
              selection: [w("none", "Keine"), w("dots", "Punkte"), w("dashes", "Striche"), w("solid", "Durchgezogen")], defaultValue: "dots"),
    ] + imageSettings

    /// Per area with background image: weaken image and text color on unchanged image (ADR 0029).
    private static var imageSettings: [DesignOption] {
        [("title", "Titelfolie"), ("section", "Section"), ("statement", "Statement"),
         ("content", "Titel + Inhalt"), ("split", "Zwei Spalten"), ("agenda", "Agenda")].flatMap { prefix, range in [
            DesignOption(name: "\(prefix)-image-soften", range: range, label: "Bild abschwächen",
                              selection: [w("on", "An"), w("off", "Aus")], defaultValue: "on", fixed: ["content", "split", "statement", "agenda"].contains(prefix)),
            DesignOption(name: "\(prefix)-image-color", range: range, label: "Textfarbe auf Bild",
                              selection: [w("auto", "Automatisch"), w("light", "Hell"), w("dark", "Dunkel")], defaultValue: "auto",
                              fixed: ["content", "split", "statement", "agenda"].contains(prefix)),
        ] }
    }

    /// Areas in the order of the Theme editor.
    public static let ranges: [String] = options.reduce(into: []) { if !$0.contains($1.range) { $0.append($1.range) } }

    /// Name of an area in the app language; `bereich` itself remains the German identifier.
    public static func rangeName(_ range: String) -> String { Localization.display(range) }

    public static func option(_ name: String) -> DesignOption? {
        options.first { $0.name == name }
    }

    /// Areas of the „Vorlagen“ tab in the Theme editor: the guide lines of the charts are in the „Diagramme und Tabellen“ tab.
    /// Only the framed slides (ADR 0047): areas consisting solely of fixed options are missing.
    public static var rangesInLayouts: [String] {
        var list = ranges.filter { range in range != "Diagramme" && options(in: range).contains { !$0.fixed } }
        // The Agenda directly follows the Titelfolie, as in the gallery of Vorlagen.
        if let agenda = list.firstIndex(of: "Agenda"), list.count > 1, agenda != 1 { list.insert(list.remove(at: agenda), at: 1) }
        return list
    }

    public static func options(`in` range: String) -> [DesignOption] {
        options.filter { $0.range == range }
    }

    /// The options that a slide of this Folienart can override (ADR 0054): those of its area, without fixed ones and without the
    /// background including image settings – that is a property of the slide of its own.
    public static func overridable(`for` kind: SlideType) -> [DesignOption] {
        let range: String? = switch kind {
        case .titleSlide: "Titelfolie"
        case .section: "Section"
        case .statement: "Statement"
        case .agenda: "Agenda"
        case .standard, .fullscreen: nil
        }
        guard let range else { return [] }
        return options(in: range).filter { option in
            !option.fixed && group(of: option) != "background"
        }
    }

    /// Whether a value is valid for the option: from its selection, or for free characters, validly written.
    public static func valid(_ value: String, `for` option: DesignOption) -> Bool {
        option.maxCharacter != nil ? option.validCharacter(value) != nil : option.selection.contains { $0.value == value }
    }

    /// A group of options in the Theme editor.
    public struct Group: Sendable {
        public let identifier: String
        public let options: [DesignOption]
        /// Name in the app language.
        public var title: String { Localization.display(Self.name(identifier)) }

        static func name(_ identifier: String) -> String {
            switch identifier {
            case "layout": "Layout"
            case "arrangement": "Anordnung"
            case "text": "Text"
            case "character": "Aufzählungszeichen"
            case "background": "Hintergrund"
            default: "Weitere"
            }
        }
    }

    /// Which group an option belongs to: where something is (layout, arrangement), what the text looks like (text, bullets),
    /// what lies behind it (background).
    static func group(of option: DesignOption) -> String {
        let n = option.name
        if n.hasSuffix("-background") || n.hasSuffix("-background-image") || option.isImageSetting { return "background" }
        if n.hasPrefix("agenda-horizontal") || n == "agenda-direction" { return "arrangement" }
        if n.hasPrefix("agenda-") { return "character" }
        if n.hasSuffix("-align") || n.hasSuffix("-valign") || n.hasSuffix("-gap") { return "layout" }
        if n.hasSuffix("-size") || n.hasSuffix("-weight") || n.hasSuffix("-color") || n.hasSuffix("-font") || n == "nested-lists" { return "text" }
        return "further"
    }

    /// The options of an area in groups, in the order layout, arrangement, text, bullets, background.
    public static func groups(`in` range: String) -> [Group] {
        let order = ["layout", "arrangement", "text", "character", "background", "further"]
        let all = options(in: range)
        return order.compactMap { identifier in
            let hits = all.filter { group(of: $0) == identifier }
            return hits.isEmpty ? nil : Group(identifier: identifier, options: hits)
        }
    }
}

extension Theme {
    /// The effective value of a Gestaltungsoption: its own, if it belongs to the selection, otherwise the default value.
    public func design(_ name: String) -> String {
        guard let option = DesignSchema.option(name) else { return designValues[name] ?? "" }
        if option.fixed { return option.defaultValue }
        if option.maxCharacter != nil {
            return designValues[name].flatMap(option.validCharacter) ?? option.defaultValue
        }
        // The number of the Agenda used to have 2XL as well; that is too large for a slide, older Themes get XL.
        if name == "agenda-number-size", designValues[name] == "2xl" { return "xl" }
        if let own = designValues[name], option.selection.contains(where: { $0.value == own }) { return own }
        return option.defaultValue
    }

    /// Contrast pairs of the Theme: those of the token schema and those its styling generates – without duplicates.
    /// Inherited tokens without their own value are resolved: without its own callout surface, the text sits on `color-surface`,
    /// and exactly this pair is checked and named in the Befund – not four times the same under a different name.
    public var contrastPairs: [ContrastPair] {
        var seen = Set<String>()
        return (TokenSchema.contrastPairs + Design.contrastPairs(for: self) + chartPairs)
            .map { ContrastPair(foreground: effectiveToken($0.foreground), background: effectiveToken($0.background),
                                minimum: $0.minimum, reason: $0.reason) }
            .filter { seen.insert("\($0.foreground)|\($0.background)").inserted }
    }

    /// Own series colors of the charts (ADR 0045): 3 : 1 against the background (WCAG 1.4.11), and the text on it (values in
    /// stacked bars) 4.5 : 1 in the background color. Inherited series colors are already covered by accent, text, info …
    private var chartPairs: [ContrastPair] {
        (1...6).flatMap { i -> [ContrastPair] in
            guard values["color-chart-\(i)"] != nil else { return [] }
            return [ContrastPair(foreground: "color-chart-\(i)", background: "color-background", minimum: 3),
                    ContrastPair(foreground: "color-background", background: "color-chart-\(i)", minimum: 4.5)]
        }
    }

    /// The token whose value actually applies: its own, otherwise the one it inherits from.
    func effectiveToken(_ name: String) -> String {
        guard let definition = TokenSchema.token(name), let inherits = definition.inheritsOf else { return name }
        if let own = values[name], definition.check(own) == nil { return name }
        return effectiveToken(inherits)
    }
}

extension Theme {
    /// The Theme for a slide: that of the deck with the slide's overrides (ADR 0054).
    public func `for`(_ slide: Slide) -> Theme {
        let format = slide.effectiveFormat
        guard !format.isEmpty else { return self }
        var new = self
        for (name, value) in format { new.designValues[name] = value }
        return new
    }
}

/// Translates the Gestaltungsoptionen of a Theme into CSS and contrast pairs.
public enum Design {
    /// CSS of the slides with overrides for the export (ADR 0054): only the rules that differ from those of the Theme, scoped
    /// to the slide (`data-format`), as with the background. Slides without overrides contribute nothing.
    public static func slidesCss(`for` deck: Deck) -> String {
        let basis = Set(css(for: deck.theme).split(separator: "\n").map(String.init))
        var blocks: [String] = []
        for (index, slide) in deck.slides.enumerated() where !slide.effectiveFormat.isEmpty {
            let rules = css(for: deck.theme.`for`(slide)).split(separator: "\n").map(String.init)
                .filter { !basis.contains($0) && !$0.hasPrefix("/*") }
            blocks += rules.map { clamped($0, onSlide: index + 1) }
        }
        return blocks.joined(separator: "\n")
    }

    /// Prefixes every selector of a rule with `section[data-format="n"]`; rules that refer to the slide itself get the attribute.
    private static func clamped(_ rule: String, onSlide number: Int) -> String {
        guard let bracket = rule.range(of: " { ") else { return rule }
        let slide = #"section[aria-roledescription][data-format="\#(number)"]"#
        let selectors = topLayer(String(rule[..<bracket.lowerBound]))
            .map { selector -> String in
                if selector.hasPrefix("section[aria-roledescription]") {
                    return slide + selector.dropFirst("section[aria-roledescription]".count)
                }
                return slide + " " + selector
            }
        return selectors.joined(separator: ", ") + rule[bracket.lowerBound...]
    }

    /// Splits at commas outside parentheses (`:is(a, b)` stays whole).
    private static func topLayer(_ selectors: String) -> [String] {
        var parts: [String] = [], current = "", depth = 0
        for character in selectors {
            if character == "(" || character == "[" { depth += 1 }
            if character == ")" || character == "]" { depth -= 1 }
            if character == ",", depth == 0 { parts.append(current.trimmingCharacters(in: .whitespaces)); current = "" } else { current.append(character) }
        }
        parts.append(current.trimmingCharacters(in: .whitespaces))
        return parts.filter { !$0.isEmpty }
    }

    /// Colors of a surface on which a Vorlage sits.
    struct Area {
        /// Token of the surface; empty for a custom background.
        let background: String
        /// CSS value for `background`.
        let css: String
        let text: String
        let heading: String
        let secondaryText: String
        /// Own color or own gradient of the Theme (ADR 0012).
        var own: Background? = nil

        init(_ choice: String) {
            switch choice {
            case "surface":
                (background, text, heading, secondaryText) = ("color-surface", "color-text", "color-heading", "color-text-muted")
            case "accent":
                (background, text, heading, secondaryText) = ("color-accent", "color-on-accent", "color-on-accent", "color-on-accent")
            default:
                (background, text, heading, secondaryText) = ("color-background", "color-text", "color-heading", "color-text-muted")
            }
            css = "var(--\(background))"
        }

        /// Custom background: text colors chosen automatically, as on a slide.
        init(own: Background, theme: Theme) {
            background = ""
            css = own.cssValue ?? "var(--color-background)"
            self.own = own
            if own.bestFontColors(for: theme) == .onAccent {
                (text, heading, secondaryText) = ("color-on-accent", "color-on-accent", "color-on-accent")
            } else {
                (text, heading, secondaryText) = ("color-text", "color-heading", "color-text-muted")
            }
        }

        /// The surface of a Vorlage in the Theme, e.g. `title` for the Titelfolie. Background color, surface and accent
        /// keep their fixed text colors and contrast pairs; with an image, the text sits on the background color.
        static func of(_ theme: Theme, _ prefix: String) -> Area {
            guard let own = theme.ownBackground("\(prefix)-background") else { return Area("background") }
            if own.kind == .color, let token = Background.token(in: own.colors[0]),
               ["color-background", "color-surface", "color-accent"].contains(token) {
                return Area(String(token.dropFirst(6)))
            }
            return Area(own: own, theme: theme)
        }

        /// Colors on which the text sits: the token value or the samples of the gradient.
        func reason(_ theme: Theme) -> [Color] {
            own?.samples(for: theme) ?? Color(css: theme.value(background)).map { [$0] } ?? []
        }
    }

    /// Title size as a step; unknown values count as `standard`.
    private static func step(_ value: String, standard: SizeStep) -> SizeStep {
        SizeStep(rawValue: value) ?? standard
    }

    /// Size of subtitle or kicker: `lg` for the standard title, one step more or less per step of the title,
    /// never smaller than the base size.
    private static func growingSize(_ title: String, standard: SizeStep, steps: Int = 0) -> String {
        let titleStep = step(title, standard: standard)
        let gap = SizeStep.allCases.firstIndex(of: titleStep)! - SizeStep.allCases.firstIndex(of: standard)!
        return "var(\(SizeStep.lg.moved(for: gap + steps, lowerBound: .md).token))"
    }

    private static func alignment(_ horizontal: String, _ vertical: String) -> String {
        let (items, text) = horizontal == "start" ? ("flex-start", "left") : ("center", "center")
        let justify = switch vertical {
        case "top": "flex-start"
        case "bottom": "flex-end"
        default: "center"
        }
        return "align-items: \(items); text-align: \(text); justify-content: \(justify);"
    }

    /// CSS of the Gestaltung; comes after the base style in the scaffold and overrides it.
    public static func css(`for` theme: Theme) -> String {
        let g = theme.design
        var lines = ["/* Theme styling (ADR 0009) */"]

        // Titelfolie, Section and Statement
        for (className, prefix, verticalOption) in [("title-slide", "title", "title-valign"), ("section", "section", "section-valign"),
                                                   ("statement", "statement", nil)] {
            let f = Area.of(theme, prefix)
            let vertical = verticalOption.map(g) ?? "middle"
            lines.append(".\(className) { background: \(f.css); color: var(--\(f.text)); \(alignment(g("\(prefix)-align"), vertical)) }")
            lines.append(".\(className) h2 { color: var(--\(f.heading)); font-size: var(\(step(g("\(prefix)-size"), standard: .xxxl).token)); }")
            if let strength = ["title", "section"].contains(prefix) ? g("\(prefix)-weight") : nil, strength != "theme" {
                lines.append(".\(className) h2 { font-weight: \(strength); }")
            }
            lines.append(".\(className) p { color: var(--\(f.secondaryText)); }")
            lines.append(".\(className) a, .\(className) code { color: inherit; }")
        }
        let sectionArea = Area.of(theme, "section")
        let eyebrowColor = switch g("section-kicker-color") {
        case "accent": "color-accent"
        case "muted": sectionArea.secondaryText
        default: sectionArea.text
        }
        let eyebrowFont = g("section-kicker-font") == "code" ? "var(--font-code)" : "inherit"
        // Also in the box (ADR 0029): kicker and title then sit in a <div class="box">.
        lines.append(".section > p:first-child, .section > .box > p:first-child { color: var(--\(eyebrowColor)); font-family: \(eyebrowFont); }")
        lines.append(".section > p:first-child, .section > .box > p:first-child { font-size: \(growingSize(g("section-size"), standard: .xxxl)); }")

        // Background image on Titelfolie, Section and Statement: weakened with veil in the surface of the Vorlage,
        // opacity computed for the worst case; unchanged (data-image-plain) without veil (ADR 0029).
        let faded = "section[aria-roledescription]:has(> img.background):not([data-image-plain])"
        for (className, prefix, addition) in [("title-slide", "title", g("subtitle-color") == "accent"),
                                          ("section", "section", g("section-kicker-color") == "accent"),
                                          ("statement", "statement", false)] {
            let f = Area.of(theme, prefix)
            let opacity = veilOpacity(for: theme, area: f, withAccent: addition)
            lines.append("section[aria-roledescription]:has(> img.background) > .\(className) { background: transparent; }")
            lines.append("\(faded) > .\(className)::before { content: \"\"; position: absolute; inset: 0; background: \(f.css); opacity: \(opacity); }")
            lines.append("section[aria-roledescription]:has(> img.background) > .\(className) > * { position: relative; }")
        }

        // Background image on all other slides: weakened with veil over the whole slide (ADR 0015, 0029).
        lines.append("\(faded):not(:has(> .title-slide, > .section, > .statement))::after { content: \"\"; position: absolute; inset: 0; background: var(--color-background); opacity: \(contentVeilOpacity(for: theme)); z-index: 0; pointer-events: none; }")

        // Agenda
        let content = switch g("agenda-numbers") {
        case "leading-zero": #"counter(agenda, decimal-leading-zero) / """#
        case "alpha": #"counter(agenda, upper-alpha) "." / """#
        case "dash": #""–" / """#
        case "custom": agendaFormat(g("agenda-marker"))
        default: #"counter(agenda) "." / """#
        }
        // The Agenda sits on its own background (color or gradient); the text colors follow it.
        let af = Area.of(theme, "agenda")
        let agendaSlide = "section[aria-roledescription]:has(.agenda)"
        lines.append("\(agendaSlide) { background: \(af.css); color: var(--\(af.text)); }")
        lines.append("\(agendaSlide) h2 { color: var(--\(af.heading)); }")
        lines.append("\(agendaSlide) .agenda > li > p, \(agendaSlide) hgroup > p { color: var(--\(af.secondaryText)); }")
        let numbersColor = switch g("agenda-number-color") {
        case "accent": "color-accent"
        case "text": af.text
        case "muted": af.secondaryText
        default: af.heading
        }
        let numbersFont = switch g("agenda-number-font") {
        case "code": "var(--font-code)"
        case "heading": "var(--font-heading)"
        default: "inherit"
        }
        lines.append(".agenda > li::before { content: \(content); color: var(--\(numbersColor)); font-family: \(numbersFont); }")
        // Vertical and horizontal have the same entry, only the arrangement of the entries differs: the size step
        // determines the title (0.6 of it, bold); the subtitle is 0.8 of the title, the number to its left 3.2 times as large as the
        // title – the digit is only about 0.7 as tall as its font and then reaches roughly across title and subtitle.
        // This way everything grows and shrinks together, and the number is always clearly larger than the text.
        let numberStep = "var(--size-\(g("agenda-number-size")))"
        let horizontal = g("agenda-direction") == "horizontal"
        if horizontal {
            // Horizontal: the entries sit side by side, left-aligned, with the column gap (48 px) between them; vertically the block gap (32 px) sits between the entries.
            let gap = "gap: var(--space-gap); font-size: calc(\(numberStep) * 0.6);"
            if g("agenda-horizontal-width") == "equal" {
                // All as wide as the longest entry (does not wrap, agendas are short).
                lines.append(".agenda { display: grid; grid-auto-flow: column; grid-auto-columns: 1fr; width: max-content; max-width: 100%; \(gap) }")
            } else {
                // Each as wide as its text, the same gap everywhere; too many wrap into the next line.
                lines.append(".agenda { display: flex; flex-direction: row; flex-wrap: wrap; \(gap) }")
            }
            // Each entry sits on one line and is never truncated. The title is bold, the subtitle normal.
            lines.append(".agenda > li { align-items: center; white-space: nowrap; font-weight: 700; }")
        } else {
            lines.append(".agenda { font-size: calc(\(numberStep) * 0.6); gap: var(--space-block); }")
            lines.append(".agenda > li { align-items: center; font-weight: 700; }")
        }
        if horizontal, g("agenda-horizontal-layout") == "top" {
            // Number on top: one column, the number above title and subtitle.
            lines.append(".agenda > li { grid-template-columns: minmax(0, 1fr); row-gap: 0.15em; }")
            lines.append(".agenda > li::before { grid-row: auto; grid-column: 1; font-size: 2.2em; line-height: 1; }")
            lines.append(".agenda > li > p { grid-column: 1; font-size: 0.8em; font-weight: 400; }")
        } else {
            // Number on the left: title and subtitle sit as a block next to the number, a lone title centered on it.
            lines.append(".agenda > li::before { grid-row: 1; align-self: center; font-size: 3.2em; line-height: 0.75; min-width: 1em; }")
            lines.append(".agenda > li:has(> p)::before { grid-row: 1 / span 2; }")
            lines.append(".agenda > li > p { font-size: 0.8em; font-weight: 400; }")
        }
        // Without a subtitle in the whole list the title gets larger (1.5 times); the number keeps its size.
        lines.append(".agenda:not(:has(> li > p)) { font-size: calc(\(numberStep) * 0.9); }")
        let numberWithoutSubtitle = horizontal && g("agenda-horizontal-layout") == "top" ? "1.5em" : "2.1em"
        lines.append(".agenda:not(:has(> li > p)) > li::before { font-size: \(numberWithoutSubtitle); }")

        // Title + Content: Folientitel at the top of every ordinary slide
        let titleUp = "section[aria-roledescription] > h2, section[aria-roledescription] > hgroup"
        lines.append("\(titleUp) { text-align: \(g("content-title-align") == "center" ? "center" : "left"); }")
        lines.append("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup > h2 { font-size: var(\(step(g("content-title-size"), standard: .xxl).token)); }")

        // Subtitle: size fixed (base style), color and font are selectable.
        func subtitleColor(_ f: Area) -> String {
            switch g("subtitle-color") {
            case "accent": "color-accent"
            case "text": f.text
            default: f.secondaryText
            }
        }
        // Subtitle: each paragraph in the <hgroup>, before or after the title (ADR 0072).
        lines.append("hgroup > p { color: var(--\(Area("background").secondaryText)); }")
        lines.append(".title-slide hgroup > p { color: var(--\(subtitleColor(Area.of(theme, "title")))); }")
        let subtitleFont = switch g("subtitle-font") {
        case "code": "var(--font-code)"
        case "heading": "var(--font-heading)"
        default: "inherit"
        }
        lines.append(".title-slide hgroup > p { font-family: \(subtitleFont); }")
        lines.append(".title-slide hgroup > p { font-size: \(growingSize(g("title-size"), standard: .xxxl, steps: -1)); }")
        lines.append("section[aria-roledescription] > hgroup > p { font-size: \(growingSize(g("content-title-size"), standard: .xxl, steps: -1)); }")
        if g("nested-lists") == "smaller" {
            // One step of the scale smaller per level, never below 24 px; hierarchies stay equally large.
            lines.append("li > ul, li > ol { font-size: max(24px, calc(1em / var(--size-scale))); }")
            lines.append(".hierarchy ul, .hierarchy ol { font-size: inherit; }")
        }

        // Two columns
        let gap = switch g("split-gap") {
        case "narrow": "calc(var(--space-gap) * 0.5)"
        case "wide": "calc(var(--space-gap) * 1.5)"
        default: "var(--space-gap)"
        }
        let columns = Classes.columnsSelector
        lines.append("\(columns) { gap: \(gap); }")

        // Callout style Rahmen (ADR 0025): fine line all around in the variant color instead of the stripe, in the border weight of the boxes;
        // „Ohne“: neither stripe nor border, the tinted surface and the symbol show the kind.
        let calloutStyle = CalloutStyle(rawValue: theme.value("callout-style")) ?? .stripe
        if calloutStyle != .stripe {
            for v in CalloutVariant.allCases.map(\.rawValue) {
                lines.append(calloutStyle == .frame
                    ? ".callout-\(v) { box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-\(v)); border: var(--border-width) solid var(--color-\(v)); }"
                    : ".callout-\(v) { box-shadow: none; }")
            }
        }

        lines += tablesCSS(theme)

        // Charts: shape of the guide lines; the ends follow the radius of the boxes (zero = square, otherwise round; ADR 0043).
        let round = SlidesScaffold.radius(in: theme) > 0
        let ends = round ? "round" : "butt"
        // Capped: a thick line weight of the Theme would let the guide lines overwhelm the axis labels.
        let width = "min(var(--line-width), 2px)"
        lines.append(".chart .zero-line { stroke-linecap: \(ends); }")
        switch g("chart-grid") {
        case "none":
            lines.append(".chart .grid { display: none; }")
        case "solid":
            lines.append(".chart .grid { stroke-dasharray: none; }")
        case "dashes":
            lines.append(".chart .grid { stroke-dasharray: calc(\(width) * 3) calc(\(width) * 4); stroke-linecap: \(ends); }")
        default:
            // Dots: with round ends a stroke of length zero whose cap draws the dot.
            lines.append(round
                ? ".chart .grid { stroke-dasharray: 0 calc(\(width) * 4); stroke-linecap: round; }"
                : ".chart .grid { stroke-dasharray: \(width) calc(\(width) * 3); stroke-linecap: butt; }")
        }

        return lines.map { "  " + $0 }.joined(separator: "\n")
    }

    /// Opacity of the veil in the surface color: just strong enough that text, secondary text and heading
    /// (and, if needed, the accent color) keep their minimum contrast even when the image at that spot
    /// is pure white or pure black. Blended as in the browser, in sRGB.
    public static func veilOpacity(`for` theme: Theme, area: String) -> String {
        let g = theme.design
        let accent = (g("section-kicker-color") == "accent" && Area.of(theme, "section").background == "color-\(area)")
            || (g("subtitle-color") == "accent" && Area.of(theme, "title").background == "color-\(area)")
        return veilOpacity(for: theme, area: area, withAccent: accent)
    }

    static func veilOpacity(`for` theme: Theme, area choice: String, withAccent: Bool) -> String {
        veilOpacity(for: theme, area: Area(choice), withAccent: withAccent)
    }

    /// With a custom gradient every spot counts: the opacity suffices for the weakest.
    static func veilOpacity(`for` theme: Theme, area f: Area, withAccent: Bool) -> String {
        var requirements: [(String, Double)] = [(f.text, 4.5), (f.secondaryText, 4.5), (f.heading, 3)]
        if withAccent { requirements.append(("color-accent", 4.5)) }
        return opacity(theme, reasons: f.reason(theme), requirements: requirements)
    }

    /// Veil over the whole slide in the background color: text, secondary text, links 4.5 : 1, headings and lines 3 : 1,
    /// the accent color 4.5 : 1 where the Gestaltung uses it as a text color on the slide (ADR 0015).
    public static func contentVeilOpacity(`for` theme: Theme) -> String {
        var requirements: [(String, Double)] = [("color-text", 4.5), ("color-text-muted", 4.5), ("color-link", 4.5),
                                                  ("color-heading", 3), ("color-border", 3)]
        if theme.design("agenda-number-color") == "accent" {
            requirements.append(("color-accent", 4.5))
        }
        return opacity(theme, reasons: Color(css: theme.value("color-background")).map { [$0] } ?? [], requirements: requirements)
    }

    /// Smallest opacity at which all requirements hold over pure white and pure black.
    private static func opacity(_ theme: Theme, reasons: [Color], requirements: [(String, Double)]) -> String {
        guard !reasons.isEmpty else { return "1" }
        let colors = requirements.compactMap { name, minimum in Color(css: theme.value(name)).map { ($0, minimum) } }
        func suffices(_ a: Double) -> Bool {
            reasons.allSatisfy { reason in
                [0.0, 255.0].allSatisfy { image in
                    func k(_ x: Int) -> Int { Int((a * Double(x) + (1 - a) * image).rounded()) }
                    let bottom = Color(red: k(reason.red), green: k(reason.green), blue: k(reason.blue))
                    return colors.allSatisfy { $0.0.contrast(to: bottom) >= $0.1 }
                }
            }
        }
        // Smallest opacity in hundredths, plus some reserve for rounding and image edges.
        guard let minimal = (0...100).first(where: { suffices(Double($0) / 100) }) else { return "1" }
        let value = min(100, minimal + 3)
        return value == 100 ? "1" : String(format: "%.2f", Double(value) / 100)
    }

    /// Color pairs that only arise through the Gestaltung; each names the option that causes it.
    /// `content` value of the bullets of an Agenda with a custom format: `{n}` is the number, everything else stays as it is.
    /// Without `{n}` a fixed character. The format is validated (no quotes, backslashes or parentheses).
    static func agendaFormat(_ format: String) -> String {
        guard let placeholder = format.range(of: "{n}") else { return "\"\(format)\" / \"\"" }
        let before = String(format[..<placeholder.lowerBound]), after = String(format[placeholder.upperBound...])
        return (before.isEmpty ? "" : "\"\(before)\" ") + "counter(agenda)" + (after.isEmpty ? "" : " \"\(after)\"") + " / \"\""
    }

    /// Table lines (ADR 0062): header row and row header thick in heading color, all others thin in the grid color.
    /// The Matrix consists of individual boxes: its headers are only labels (ADR 0062).
    private static func tablesCSS(_ theme: Theme) -> [String] {
        let allThick = theme.value("table-lines-weight") == TablesLineWidth.all.value
        let thick = "max(var(--border-width), var(--line-width))"
        let thin = allThick ? thick : "1px"
        let t = "table:not(.matrix)"
        let header = "var(--color-heading)"
        var z = ["/* Table lines: \(allThick ? "all thick" : "header thick") */",
                 "\(t) { border: 0; }",
                 "\(t) :is(th, td) { border-bottom: \(thin) solid var(--color-chart-grid); }"]
        z += ["\(t) > :is(tbody, tfoot):last-of-type > tr:last-child > :is(th, td) { border-bottom: 0; }",
              "\(t) th { background: none; color: \(header); }",
              "\(t) th[scope=\"col\"] { border-bottom: \(thick) solid \(header); }",
              "\(t) th[scope=\"row\"] { border-right: \(thick) solid \(header); }",
              // The line of the row header runs through the header row: the first header cell carries it as well.
              "\(t):has(th[scope=\"row\"]) tr:has(> th[scope=\"col\"]) > th[scope=\"col\"]:first-child { border-right: \(thick) solid \(header); }",
              // The empty cell at the top left belongs to both headers: it carries the lines of header row and row header.
              "\(t) tr:has(> th[scope=\"col\"]) > td:empty:first-child { border-bottom: \(thick) solid \(header); border-right: \(thick) solid \(header); }",
              ".matrix th { background: none; color: \(header); border: 0; border-radius: 0; }"]
        return z
    }

    static func contrastPairs(`for` theme: Theme) -> [ContrastPair] {
        let g = theme.design
        var pairs: [ContrastPair] = []
        for (prefix, range) in [("title", "Titelfolie"), ("section", "Section"), ("statement", "Statement"), ("agenda", "Agenda")] {
            let f = Area.of(theme, prefix)
            // Custom backgrounds are checked by `Theme.hintergrundProbleme` at every spot.
            guard f.own == nil else { continue }
            let reason = "\(range): Hintergrund"
            pairs.append(.init(foreground: f.heading, background: f.background, minimum: 3, reason: reason))
            pairs.append(.init(foreground: f.text, background: f.background, minimum: 4.5, reason: reason))
            pairs.append(.init(foreground: f.secondaryText, background: f.background, minimum: 4.5, reason: reason))
        }
        if g("section-kicker-color") == "accent", Area.of(theme, "section").own == nil {
            pairs.append(.init(foreground: "color-accent", background: Area.of(theme, "section").background,
                               minimum: 4.5, reason: "Section: Dachzeile"))
        }
        if g("agenda-number-color") == "accent" {
            let af = Area.of(theme, "agenda")
            if af.own == nil {
                pairs.append(.init(foreground: "color-accent", background: af.background, minimum: 4.5, reason: "Agenda: Aufzählungszeichen"))
            }
        }
        if g("subtitle-color") == "accent" {
            if Area.of(theme, "title").own == nil {
                pairs.append(.init(foreground: "color-accent", background: Area.of(theme, "title").background,
                                   minimum: 4.5, reason: "Titelfolie: Farbe des Untertitels"))
            }
        }
        return pairs
    }
}

extension DesignSchema {
    /// Slide for the preview of an area in the Theme editor.
    /// Sample image for the preview of box and veil: colorful gradient as an embedded SVG, not a medium.
    static let sampleImage = "data:image/svg+xml;charset=utf-8,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 9' preserveAspectRatio='none'%3E%3Cdefs%3E%3ClinearGradient id='g' x1='0' y1='0' x2='1' y2='1'%3E%3Cstop offset='0' stop-color='%23f9d36b'/%3E%3Cstop offset='0.5' stop-color='%2329c7ac'/%3E%3Cstop offset='1' stop-color='%23142a66'/%3E%3C/linearGradient%3E%3C/defs%3E%3Crect width='16' height='9' fill='url(%23g)'/%3E%3Ccircle cx='12' cy='3' r='2.5' fill='%23ffffff' fill-opacity='0.8'/%3E%3C/svg%3E"

    /// The same sample image for previews in the app, e.g. in the element gallery.
    public static var sampleImageURL: String { sampleImage }

    public static func sampleSlide(`for` range: String, withBackgroundImage: Bool) -> Slide {
        let slide = sampleSlide(for: range)
        guard withBackgroundImage else { return slide }
        return Slide(id: slide.id, html: slide.html, background: .image(sampleImage))
    }

    /// - Parameter agendaGleichBreit: For the Agenda with „Gleich breit“ entries of similar length, otherwise clearly different lengths –
    ///   so the difference between the two widths is visible in the preview. `agendaMitUntertitel`: without subtitle only the titles.
    public static func sampleSlide(`for` range: String, agendaEqualWide: Bool = false, agendaWithSubtitle: Bool = true) -> Slide {
        // Texts in the app language: the preview belongs to the interface, not to a deck.
        func w(_ text: String) -> String { Localization.display(text) }
        // Agenda: „Gleich breit“ with entries of similar length, „Nach Inhalt“ with clearly different lengths (title, subtitle).
        func agendaHTML() -> String {
            let points: [(String, String?)] = agendaEqualWide
                ? [("Async/Await", "Ohne Callbacks"), ("Task Groups", "Strukturiert"), ("Fehlerfälle", "Sauber beenden"), ("Diskussion", "Offene Punkte")]
                : [("Async/Await", "Ohne Callbacks"), ("Tasks", "Parallel"), ("Fehlerbehandlung", "Sicher scheitern"), ("Fragen", nil)]
            let list = points.map { title, subtitle in
                "<li>\(w(title))" + (agendaWithSubtitle ? subtitle.map { "<p>\(w($0))</p>" } ?? "" : "") + "</li>"
            }.joined()
            return "<h2>\(w("Agenda"))</h2><ol>\(list)</ol>"
        }
        // Content as from a developer talk, matching the sample slides of the token groups.
        let html: String = switch range {
        case "Titelfolie":
            "<hgroup>\n  <h2>\(w("Async/Await in der Praxis"))</h2>\n  <p>\(w("Swift Concurrency ohne Callback-Chaos"))</p>\n</hgroup>"
        case "Section":
            "<p>\(w("Teil 2"))</p><h2>\(w("Fehlerbehandlung mit Tasks"))</h2>"
        case "Statement":
            "<h2>\(w("Was passiert, wenn ein Task abgebrochen wird?"))</h2>\n<p>\(w("Spoiler: weniger, als man denkt."))</p>"
        case "Agenda": agendaHTML()
        case "Diagramme":
            "<h2>\(w("Anfragen pro Quartal"))</h2>\n<table class=\"chart-bar\">\n  <caption>\(w("Umsatz je Quartal"))</caption>\n  <tr>\n    <td></td>\n    <th scope=\"col\">\(w("Web"))</th>\n  </tr>\n  <tr>\n    <th scope=\"row\">Q1</th>\n    <td>30</td>\n  </tr>\n  <tr>\n    <th scope=\"row\">Q2</th>\n    <td>50</td>\n  </tr>\n  <tr>\n    <th scope=\"row\">Q3</th>\n    <td>38</td>\n  </tr>\n  <tr>\n    <th scope=\"row\">Q4</th>\n    <td>62</td>\n  </tr>\n</table>"
        case "Titel + Inhalt":
            "<hgroup>\n  <h2>\(w("Tasks im Überblick"))</h2>\n  <p>\(w("Was Swift für uns verwaltet"))</p>\n</hgroup>\n<ul>\n  <li>\(w("Jeder Task hat einen Besitzer"))</li>\n  <li>\(w("Abbruch wird weitergegeben"))</li>\n  <li>\(w("Prioritäten werden vererbt"))</li>\n</ul>"
        default:
            #"<h2>\#(w("Vorher und nachher"))</h2><div class="columns"><div><p>\#(w("Verschachtelte Callbacks, Fehlerbehandlung in jedem Zweig."))</p></div><div><p>\#(w("Linearer Code mit try await und einem einzigen catch."))</p></div></div>"#
        }
        let kind: SlideType = switch range {
        case "Titelfolie": .titleSlide
        case "Section": .section
        case "Statement": .statement
        case "Agenda": .agenda
        default: .standard
        }
        return Slide(id: "sample-\(range)", html: html, slideType: kind)
    }
}
