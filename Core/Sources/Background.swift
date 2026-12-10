import Foundation

/// Background of a slide: a property of its own outside its HTML (ADR 0012).
/// Colors are free; the text colors are chosen by the app, and the contrast is checked at every spot.
public struct Background: Codable, Equatable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case color, gradient, image
    }

    public enum Direction: String, Codable, Sendable, CaseIterable {
        case byBottom = "to-bottom"
        case byRight = "to-right"
        case diagonal = "to-bottom-right"
        case circle = "radial"

        public var name: String {
            let name = switch self {
            case .byBottom: "Downward"
            case .byRight: "To the right"
            case .diagonal: "Diagonal"
            case .circle: "Radial"
            }
            return Localization.display(name)
        }
    }

    public enum Display: String, Codable, Sendable, CaseIterable {
        case fill = "cover"
        case fit = "contain"

        public var name: String { Localization.display(self == .fill ? "Fill" : "Fit") }
    }

    public var kind: Kind
    /// Colors: one for color, two for gradient. Each is a custom color (`#rrggbb`) or a Theme color
    /// as a reference to the token (`var(--color-accent)`) that moves along with the Theme.
    public var colors: [String]
    public var direction: Direction
    /// Name of the medium for image.
    public var medium: String?
    public var display: Display

    public init(kind: Kind, colors: [String] = [], direction: Direction = .byBottom, medium: String? = nil,
                display: Display = .fill) {
        self.kind = kind
        self.colors = colors.map { RGBColor(css: $0)?.hex ?? $0.trimmingCharacters(in: .whitespaces) }
        self.direction = direction
        self.medium = medium
        self.display = display
    }

    public static func color(_ color: String) -> Background {
        Background(kind: .color, colors: [color])
    }

    public static func gradient(_ of: String, _ to: String, direction: Direction = .byBottom) -> Background {
        Background(kind: .gradient, colors: [of, to], direction: direction)
    }

    public static func image(_ medium: String, display: Display = .fill) -> Background {
        Background(kind: .image, medium: medium, display: display)
    }
}

/// Which text colors apply on a custom background.
public enum FontColors: String, Sendable {
    /// Text, secondary text, heading and link as in the Theme.
    case theme
    /// Consistently the text color on accent (`--color-on-accent`).
    case onAccent
}

// MARK: - Contrast

extension Background {
    /// How many samples a gradient gets across the whole surface.
    static let samplesPerGradient = 51

    /// Token name of a reference like `var(--color-accent)`; `nil` for a custom color.
    static func token(in value: String) -> String? {
        guard value.hasPrefix("var(--"), value.hasSuffix(")") else { return nil }
        let name = String(value.dropFirst(6).dropLast())
        return TokenSchema.token(name)?.kind == .color ? name : nil
    }

    /// Is the value an opaque color or a reference to a color token?
    static func isValid(_ value: String) -> Bool {
        token(in: value) != nil || RGBColor(css: value) != nil
    }

    /// The color value, with references resolved in the Theme.
    public static func color(_ value: String, theme: Theme) -> RGBColor? {
        token(in: value).map { RGBColor(css: theme.value($0)) } ?? RGBColor(css: value)
    }

    private var countOk: Bool { colors.count == (kind == .gradient ? 2 : 1) }

    /// Colors at densely distributed spots of the surface, blended in sRGB as in the browser.
    /// Empty for image or invalid colors.
    public func samples(`for` theme: Theme) -> [RGBColor] {
        guard kind != .image, countOk else { return [] }
        let colors = colors.compactMap { Self.color($0, theme: theme) }
        guard colors.count == self.colors.count else { return [] }
        guard kind == .gradient else { return colors }
        let (a, b) = (colors[0], colors[1])
        return (0..<Self.samplesPerGradient).map { i in
            let t = Double(i) / Double(Self.samplesPerGradient - 1)
            func k(_ x: Int, _ y: Int) -> Int { Int((Double(x) + (Double(y) - Double(x)) * t).rounded()) }
            return RGBColor(red: k(a.red, b.red), green: k(a.green, b.green), blue: k(a.blue, b.blue))
        }
    }

    /// Does the surface have only valid colors? An image does not count as a color.
    public var hasValidColors: Bool { kind == .image || (countOk && colors.allSatisfy(Self.isValid)) }

    /// Requirements per text color group: token and minimum contrast.
    private static func requirements(_ font: FontColors) -> [(String, Double)] {
        switch font {
        case .theme: [("color-text", 4.5), ("color-text-muted", 4.5), ("color-link", 4.5), ("color-heading", 3)]
        case .onAccent: [("color-on-accent", 4.5)]
        }
    }

    /// How well a group meets the requirements (≥ 1 suffices) and the smallest contrast of the body text.
    private func rating(_ font: FontColors, _ theme: Theme) -> (fulfillment: Double, contrast: Double)? {
        let samples = samples(for: theme)
        guard !samples.isEmpty else { return nil }
        var fulfillment = Double.infinity
        var contrast = Double.infinity
        for (token, minimum) in Self.requirements(font) {
            guard let color = RGBColor(css: theme.value(token)) else { return nil }
            let worst = samples.map { color.contrast(to: $0) }.min()!
            fulfillment = min(fulfillment, worst / minimum)
            if minimum >= 4.5 { contrast = min(contrast, worst) }
        }
        return (fulfillment, contrast)
    }

    private func bestGroup(_ theme: Theme) -> (font: FontColors, fulfillment: Double, contrast: Double)? {
        [FontColors.theme, .onAccent]
            .compactMap { s in rating(s, theme).map { (s, $0.fulfillment, $0.contrast) } }
            .max { $0.fulfillment < $1.fulfillment }
    }

    /// The text colors with the better contrast; `nil` if no group suffices everywhere (or for an image).
    public func fontColors(`for` theme: Theme) -> FontColors? {
        guard let best = bestGroup(theme), best.fulfillment >= 1 else { return nil }
        return best.font
    }

    /// The text color group with the better contrast – even if it does not suffice everywhere.
    func bestFontColors(`for` theme: Theme) -> FontColors? {
        bestGroup(theme)?.font
    }

    /// Smallest contrast of the body text with the better text color group – even if it does not suffice.
    public func contrast(`for` theme: Theme) -> Double? {
        bestGroup(theme)?.contrast
    }

    /// Does the accent color suffice as a text color everywhere on the background?
    func accentSuffices(_ theme: Theme) -> Bool {
        guard let accent = RGBColor(css: theme.value("color-accent")) else { return false }
        return samples(for: theme).allSatisfy { accent.contrast(to: $0) >= 4.5 }
    }
}

// MARK: - CSS and HTML

extension Background {
    /// CSS value for `background`; `nil` for an image or invalid colors.
    public var cssValue: String? { cssValue(colors) }

    /// CSS value with resolved references – for the slide that redefines text tokens.
    func cssValue(resolved theme: Theme) -> String? {
        cssValue(colors.map { Self.color($0, theme: theme)?.hex ?? $0 })
    }

    private func cssValue(_ colors: [String]) -> String? {
        guard kind != .image, hasValidColors else { return nil }
        guard kind == .gradient else { return colors[0] }
        let stops = colors.joined(separator: ", ")
        return switch direction {
        case .byBottom: "linear-gradient(to bottom, \(stops))"
        case .byRight: "linear-gradient(to right, \(stops))"
        case .diagonal: "linear-gradient(to bottom right, \(stops))"
        case .circle: "radial-gradient(circle, \(stops))"
        }
    }

    /// Source of the image: reference into the deck, or an embedded sample image (`data:`) for previews.
    var imageSource: String? {
        guard kind == .image, let medium, !medium.isEmpty else { return nil }
        return medium.hasPrefix("data:") ? medium : Deck.reference(onMedium: medium)
    }

    /// The decorative `<img>` of the background image, as the scaffold inserts it.
    public var imageHTML: String? {
        imageSource.map { source in
            let className = display == .fit ? "background contain" : "background"
            return #"<img class="\#(className)" src="\#(SlidesScaffold.masked(source))" alt="">"#
        }
    }

    /// Attributes of the `<section>` through which the CSS addresses the slide: `data-background` for the slide's own CSS,
    /// `data-image-plain` for a background image without veil (ADR 0029).
    /// `data-format` for slides with overrides of the design (ADR 0054); scopes their rules in the export to the slide.
    static func formatAttribute(`for` slide: Slide, number: Int) -> String {
        slide.effectiveFormat.isEmpty ? "" : #" data-format="\#(number)""#
    }

    static func attribute(`for` slide: Slide, number: Int, in deck: Deck) -> String {
        var attribute = ""
        if slide.background?.cssValue != nil || deck.textColorOnImage(for: slide) != nil {
            attribute += #" data-background="\#(number)""#
        }
        if deck.imageData(for: slide) != nil, !deck.theme.imageFaded(for: slide) { attribute += " data-image-plain" }
        return attribute
    }

    /// CSS for color, gradient and text color on image of all slides of a deck.
    public static func css(`for` deck: Deck) -> String {
        deck.slides.enumerated()
            .map { css(for: $1, number: $0 + 1, in: deck) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    /// CSS of a slide: color and gradient, or, for an unchanged image, the text color on the image (ADR 0029).
    static func css(`for` slide: Slide, number: Int, in deck: Deck) -> String {
        let theme = deck.theme
        if let color = deck.textColorOnImage(for: slide) {
            let p = #"section[data-background="\#(number)"]"#
            let textTokens = ["color-text", "color-text-muted", "color-heading", "color-link", "color-border"]
            let original = textTokens.map { "--\($0): \(theme.value($0));" }.joined(separator: " ")
            return [
                "\(p) { \(textTokens.map { "--\($0): \(color);" }.joined(separator: " ")) }",
                // Title, subtitle and kicker in this one color; boxes keep their colors.
                "\(p) :is(.title-slide, .section, .statement) :is(h2, p):not(.box *) { color: \(color); }",
                "\(p) :is(.box, \(Classes.boxListenSelector) > li, .hierarchy .node, .matrix td, pre, th, :not(pre) > code, :is(.callout-info, .callout-success, .callout-warning, .callout-error)) { \(original) }",
            ].joined(separator: "\n")
        }
        guard let h = slide.background, let value = h.cssValue(resolved: theme) else { return "" }
        let p = #"section[data-background="\#(number)"]"#
        let font = h.fontColors(for: theme) ?? .theme
        var lines: [String] = []
        // Borders and arrows change as well, otherwise they would be dark on a dark background.
        let textTokens = ["color-text", "color-text-muted", "color-heading", "color-link", "color-border"]
        if font == .onAccent {
            let on = theme.value("color-on-accent")
            lines.append("\(p) { background: \(value); \(textTokens.map { "--\($0): \(on);" }.joined(separator: " ")) }")
            // Surfaces on the slide keep their checked Theme colors.
            let original = textTokens.map { "--\($0): \(theme.value($0));" }.joined(separator: " ")
            lines.append("\(p) :is(.box, \(Classes.boxListenSelector) > li, .hierarchy .node, .matrix td, pre, th, :not(pre) > code, :is(.callout-info, .callout-success, .callout-warning, .callout-error)) { \(original) }")
            lines.append("\(p) :is(th, :not(pre) > code) { color: var(--color-text); }")
        } else {
            lines.append("\(p) { background: \(value); }")
        }

        // Title slide, Section and Statement become transparent and take on the chosen text colors.
        let g = theme.design
        let accent = font == .theme && h.accentSuffices(theme)
        func color(_ choice: String, _ standard: String) -> String {
            switch choice {
            case "accent": accent ? "color-accent" : "color-text-muted"
            case "text": "color-text"
            case "muted": "color-text-muted"
            case "heading": "color-heading"
            default: standard
            }
        }
        let layouts = "\(p) > :is(.title-slide, .section, .statement)"
        lines.append("\(layouts) { background: transparent; color: var(--color-text); }")
        lines.append("\(layouts) h2 { color: var(--color-heading); }")
        lines.append("\(layouts) p { color: var(--color-text-muted); }")
        lines.append("\(p) hgroup > p { color: var(--color-text-muted); }")
        lines.append("\(layouts) hgroup > p { color: var(--\(color(g("subtitle-color"), "color-text-muted"))); }")
        lines.append("\(p) > .section > p:first-child { color: var(--\(color(g("section-kicker-color"), "color-text"))); }")
        lines.append("\(p) .agenda > li::before { color: var(--\(color(g("agenda-number-color"), "color-heading"))); }")
        return lines.map { "  " + $0 }.joined(separator: "\n")
    }

    /// Takes over a `<img class="background">` from the HTML of older decks as a property and removes it.
    static func adopt(from html: String) -> (html: String, background: Background?) {
        let images = HTMLFragment(html).elements("img")
            .filter { ($0.attribute("class") ?? "").split(separator: " ").contains("background") }
        guard let first = images.first else { return (html, nil) }
        let without = html.replacing(/<img\b[^>]*\bclass="[^"]*\bbackground\b[^"]*"[^>]*>\n?/, with: "")
        let medium = first.attribute("src").flatMap(ReferenceCheck.mediumName(from:))
        return (without, medium.map { .image($0) })
    }
}

// MARK: - Slide and deck

extension Slide {
    /// Name of the medium set as the background image.
    public var backgroundMedium: String? {
        background?.kind == .image ? background?.medium : nil
    }
}

extension Deck {
    /// Sets or removes (`nil`) the background of a slide. The HTML remains untouched.
    public mutating func setBackground(_ background: Background?, `for` id: Slide.ID) {
        guard let index = slides.firstIndex(where: { $0.id == id }) else { return }
        slides[index].background = background
    }
}

// MARK: - Suggestions

/// A Theme color as a suggestion for color and gradient.
public struct ColorSuggestion: Equatable, Hashable, Sendable {
    public let name: String
    /// Stored value: reference to the token, e.g. `var(--color-accent)`.
    public let value: String
    /// Resolved value in the Theme, for display.
    public let hex: String

    public init(name: String, value: String, hex: String) {
        self.name = name
        self.value = value
        self.hex = hex
    }
}

extension Background {
    private static let suggestionTokens = [("Background", "color-background"), ("Surface", "color-surface"),
                                           ("Accent", "color-accent"), ("Heading", "color-heading"), ("Text", "color-text")]

    /// The colors of the Theme as suggestions; equal values only once, with combined names.
    public static func suggestions(`for` theme: Theme) -> [ColorSuggestion] {
        var result: [(names: [String], token: String, hex: String)] = []
        for (name, token) in suggestionTokens {
            guard let hex = RGBColor(css: theme.value(token))?.hex else { continue }
            if let i = result.firstIndex(where: { $0.hex == hex }) {
                result[i].names.append(name)
            } else {
                result.append(([name], token, hex))
            }
        }
        return result.map { ColorSuggestion(name: $0.names.map(Localization.display).joined(separator: ", "), value: "var(--\($0.token))", hex: $0.hex) }
    }

    /// Readable name of a color value: the name of the Theme color or the hex value.
    public static func name(of value: String, theme: Theme) -> String {
        guard let token = token(in: value) else { return value }
        return suggestionTokens.first { $0.1 == token }.map { Localization.display($0.0) } ?? token
    }

    /// Placeholder image for editing: gray with an image symbol, never in presentation or export.
    static let placeholderImage = "data:image/svg+xml;charset=utf-8,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 160 90' preserveAspectRatio='xMidYMid slice'%3E%3Crect width='160' height='90' fill='%23d9dce1'/%3E%3Cg fill='none' stroke='%239aa0a9' stroke-width='2.5' stroke-linejoin='round'%3E%3Crect x='62' y='30' width='36' height='30' rx='3'/%3E%3Cpath d='M62 54l10-10 8 8 6-6 12 12'/%3E%3C/g%3E%3Ccircle cx='89' cy='38' r='3' fill='%239aa0a9'/%3E%3C/svg%3E"

    static var placeholderHTML: String {
        #"<img class="background placeholder" src="\#(placeholderImage)" alt="">"#
    }
}

// MARK: - Theme

/// A contrast problem of a custom background in the Theme.
public struct BackgroundProblem: Equatable, Sendable {
    /// Area in the Theme editor, e.g. “Title slide”.
    public let range: String
    public let message: String
}

extension Theme {
    static let layoutsBackgrounds = [("title", "Title slide", "title-slide"), ("section", "Section", "section"),
                                        ("statement", "Statement", "statement"), ("agenda", "Agenda", "agenda")]

    /// Earlier selections that now count as a color with the corresponding token.
    private static let earlierColors: Set<String> = ["background", "surface", "accent"]

    /// Theme color that a layout has without its own specification.
    private static let standardColors = ["title-background": "color-background", "section-background": "color-accent",
                                         "statement-background": "color-background", "agenda-background": "color-background"]

    /// Selected fill of a layout: `color`, `gradient` or `image`; earlier values count as `color`.
    public func backgroundChoice(_ option: String) -> String {
        if let raw = designValues[option], Self.earlierColors.contains(raw) { return "color" }
        // An image in the Theme exists only for title slide and Section; earlier choices for Statement and Agenda count as color.
        if ["statement-background", "agenda-background"].contains(option), design(option) == "image" { return "color" }
        return design(option)
    }

    /// Color or gradient of a layout; `nil` for an image.
    public func ownBackground(_ option: String) -> Background? {
        switch backgroundChoice(option) {
        case "color":
            if let h = backgrounds[option], h.kind == .color { return h }
            if let raw = designValues[option], Self.earlierColors.contains(raw) { return .color("var(--color-\(raw))") }
            return .color("var(--\(Self.standardColors[option] ?? "color-background"))")
        case "gradient":
            if let h = backgrounds[option], h.kind == .gradient { return h }
            return .gradient("var(--color-heading)", "var(--color-accent)")
        default:
            return nil
        }
    }

    /// Contrast problems of the colors and gradients that are not already checked as a token pair (rule “Contrast in the theme”).
    public var backgroundProblems: [BackgroundProblem] {
        var problems: [BackgroundProblem] = []
        for (prefix, range, _) in Self.layoutsBackgrounds {
            guard let h = Design.Area.of(self, prefix).own else { continue }
            if !h.hasValidColors {
                problems.append(.init(range: range, message: L("The background has an invalid color.")))
                continue
            }
            if h.fontColors(for: self) == nil {
                let atBest = h.contrast(for: self).map { String(format: "%.2f", $0) } ?? "–"
                // No value for a gradient: the app only sees samples, not every spot.
                problems.append(.init(range: range, message: h.kind == .gradient
                    ? L("The text may not be readable everywhere on the gradient. Check yourself whether it is easy to read, or choose lighter or darker colors.")
                    : L("No text color has enough contrast on the background (at best \(atBest) : 1, 4.5 : 1 required).")))
            }
            if prefix == "section", design("section-kicker-color") == "accent", !h.accentSuffices(self) {
                problems.append(.init(range: range, message: L("The kicker in accent color has too little contrast on the background (4.5 : 1 required).")))
            }
            if prefix == "title", design("subtitle-color") == "accent", !h.accentSuffices(self) {
                problems.append(.init(range: range, message: L("The subtitle in accent color has too little contrast on the background (4.5 : 1 required).")))
            }
        }
        return problems
    }

    /// Option of the layout on which the slide sits: `title-background`, `section-background`, `statement-background`
    /// or, for ordinary slides, `split-` (slides with `columns`), `agenda-` or `content-background-image` (ADR 0015).
    private func backgroundOption(`for` slide: Slide) -> (option: String, range: String) {
        let kind = slide.effectiveSlideType
        if let layout = Self.layoutsBackgrounds.first(where: { $0.2 == kind.className }) {
            return ("\(layout.0)-background", layout.1)
        }
        if kind == .agenda { return ("agenda-background", "Agenda") }
        let classes = Set(HTMLFragment(slide.html).allElements.flatMap { ($0.attribute("class") ?? "").split(separator: " ").map(String.init) })
        if !classes.isDisjoint(with: Classes.columnsClasses) { return ("split-background-image", "Two Columns") }
        if classes.contains("agenda") { return ("agenda-background", "Agenda") }
        return ("content-background-image", "Title + Content")
    }

    /// Area whose Theme image a slide without its own background shows – provided the Theme has chosen “Image”
    /// there and stored an image (ADR 0028).
    public func themeImage(`for` slide: Slide) -> String? {
        let option = backgroundOption(for: slide).option
        return backgroundChoice(option) == "image" && images[option] != nil ? option : nil
    }

    /// Prefix of the image settings of an area, e.g. `title` or `content` (ADR 0029).
    func imagePrefix(`for` slide: Slide) -> String {
        let option = backgroundOption(for: slide).option
        return String(option.prefix { $0 != "-" })
    }

    /// Whether the veil lies over the background image: choice of the slide, otherwise of the Theme (ADR 0029).
    public func imageFaded(`for` slide: Slide) -> Bool {
        slide.imageFade ?? (design("\(imagePrefix(for: slide))-image-soften") != "off")
    }

    /// Text color on unchanged image: choice of the slide, otherwise of the Theme.
    public func imageTextColor(`for` slide: Slide) -> ImageTextColor {
        slide.imageTextColor ?? ImageTextColor(rawValue: design("\(imagePrefix(for: slide))-image-color")) ?? .automatically
    }

    /// The lighter and the darker of text and background color.
    public var lightAndDark: (light: String, dark: String) {
        let (a, b) = (value("color-text"), value("color-background"))
        let la = RGBColor(css: a)?.luminance ?? 0, lb = RGBColor(css: b)?.luminance ?? 1
        return la >= lb ? (a, b) : (b, a)
    }

    /// Does the Theme provide a background image for the layout of this slide?
    public func providesImageBefore(`for` slide: Slide) -> Bool {
        backgroundChoice(backgroundOption(for: slide).option) == "image"
    }

    /// What the Theme specifies as the background for this slide, e.g. “Title slide: Gradient”.
    public func backgroundName(`for` slide: Slide) -> String {
        let (option, range) = backgroundOption(for: slide)
        if option.hasSuffix("-background-image"), backgroundChoice(option) != "image" {
            return L("Color \(Background.name(of: "var(--color-background)", theme: self))")
        }
        let name: String = switch backgroundChoice(option) {
        case "gradient": L("Gradient")
        case "image": L("Image")
        default: L("Color \(ownBackground(option).map { Background.name(of: $0.colors.first ?? "", theme: self) } ?? "")")
        }
        return "\(DesignSchema.rangeName(range)): \(name)"
    }
}

// MARK: - Text on background image (ADR 0029)

extension Deck {
    /// The background image of a slide: its own or – without its own background – that of the Theme.
    public func imageData(`for` slide: Slide) -> Data? {
        if let h = slide.background {
            guard h.kind == .image, let medium = h.medium else { return nil }
            return media[medium]
        }
        return theme.themeImage(for: slide).flatMap { theme.images[$0] }
    }

    /// Area in which the text sits (fractions, y from the top): from alignment and position of the layout; for content slides
    /// the whole image. Generously sized.
    func textArea(`for` slide: Slide) -> (x0: Double, y0: Double, x1: Double, y1: Double) {
        guard let prefix = ["titleSlide": "title", "section": "section", "statement": "statement"][slide.effectiveSlideType.rawValue]
        else { return (0, 0, 1, 1) }
        let (x0, x1) = theme.design("\(prefix)-align") == "start" ? (0.0, 0.8) : (0.1, 0.9)
        let vertical = prefix == "statement" ? "middle" : theme.design("\(prefix)-valign")
        let (y0, y1) = switch vertical {
        case "top": (0.0, 0.55)
        case "bottom": (0.45, 1.0)
        default: (0.2, 0.8)
        }
        return (x0, y0, x1, y1)
    }

    /// Grid of the image and the part of it visible on the slide in the text area (fractions 0…1 in the image).
    /// What is visible on the slide is checked: with “Fill” the slide shows only a central crop.
    private func imageInTextArea(`for` slide: Slide) -> (grid: ImageGrid, x0: Double, y0: Double, x1: Double, y1: Double)? {
        guard let data = imageData(for: slide), let grid = ImageAnalysis.grid(data) else { return nil }
        let b = textArea(for: slide)
        let fit = slide.background?.display == .fit
        let image = Double(grid.width) / Double(grid.height)
        let slide = Double(SlidesScaffold.width) / Double(SlidesScaffold.height)
        // Slide coordinate → image coordinate per axis: fraction that the image occupies or shows on the slide.
        func axis(_ v: Double, share: Double, fit: Bool) -> Double {
            fit ? min(1, max(0, (v - (1 - share) / 2) / share)) : 0.5 + (v - 0.5) * share
        }
        var (x0, x1, y0, y1) = (b.x0, b.x1, b.y0, b.y1)
        if image < slide {
            let share = image / slide
            if fit { (x0, x1) = (axis(x0, share: share, fit: true), axis(x1, share: share, fit: true)) }
            else { (y0, y1) = (axis(y0, share: share, fit: false), axis(y1, share: share, fit: false)) }
        } else if image > slide {
            let share = slide / image
            if fit { (y0, y1) = (axis(y0, share: share, fit: true), axis(y1, share: share, fit: true)) }
            else { (x0, x1) = (axis(x0, share: share, fit: false), axis(x1, share: share, fit: false)) }
        }
        return (grid, x0, y0, x1, y1)
    }

    /// Worst contrast of a color against the image in the text area; `nil` without a readable image.
    public func contrastOnImage(`for` slide: Slide, color: String) -> Double? {
        guard let f = RGBColor(css: color), let a = imageInTextArea(for: slide) else { return nil }
        return a.grid.worstContrast(f, x0: a.x0, y0: a.y0, x1: a.x1, y1: a.y1)
    }

    /// Fraction of the text area on which a color reaches at least 4.5 : 1; `nil` without a readable image.
    func readableShareOnImage(`for` slide: Slide, color: String) -> Double? {
        guard let f = RGBColor(css: color), let a = imageInTextArea(for: slide) else { return nil }
        return a.grid.readableShare(f, x0: a.x0, y0: a.y0, x1: a.x1, y1: a.y1)
    }

    /// Text color on unchanged image; `nil` if the slide has no image or it is weakened.
    public func textColorOnImage(`for` slide: Slide) -> String? {
        guard imageData(for: slide) != nil, !theme.imageFaded(for: slide) else { return nil }
        let (light, dark) = theme.lightAndDark
        switch theme.imageTextColor(for: slide) {
        case .light: return light
        case .dark: return dark
        case .automatically:
            // The color that is readable on the larger part of the image. With an equal fraction (e.g. a calm image on which
            // both reach fully or not at all), the worst point decides.
            let a = (light: readableShareOnImage(for: slide, color: light) ?? 0, dark: readableShareOnImage(for: slide, color: dark) ?? 0)
            if abs(a.light - a.dark) > 0.005 { return a.light > a.dark ? light : dark }
            let k = (light: contrastOnImage(for: slide, color: light) ?? 0, dark: contrastOnImage(for: slide, color: dark) ?? 0)
            return k.light > k.dark ? light : dark
        }
    }
}

