import Foundation

/// A Token of the token schema: a named design value with default value and check rule.
public struct TokenDefinition: Equatable, Sendable {
    public enum Kind: String, Sendable {
        case color, font, size, gap, radius, ratio
        /// Font weight 100–900 in steps of one hundred.
        case fontWeight
        /// Letter spacing in `em`, e.g. `-0.02em`.
        case tracking
        /// Number without unit in the allowed `bereich`, e.g. line height or factor.
        case number
        /// Stroke width in px in the allowed `bereich`.
        case line
        /// Style of the callouts: only the values of `CalloutStil`.
        case calloutStyle
        /// One of a few options that `TokenSchema.auswahl` names for the Token (tables).
        case selection
    }

    public let name: String
    public let kind: Kind
    public let description: String
    /// Description in the app language.
    public var descriptionText: String { Localization.display(description) }
    /// Title in the app language – this is how the UI names the Token, never by its name (ADR 0019).
    public var titleText: String { Localization.display(TokenSchema.title[name] ?? name) }
    public let defaultValue: String
    /// Lower bound in px for sizes and spacing.
    public let minimumPx: Double?
    /// Allowed range for number, letter spacing (in em) and line (in px).
    public var range: ClosedRange<Double>? = nil
    /// Without its own value, this Token's value applies – so the look of existing Themes stays the same.
    public var inheritsOf: String? = nil
    /// Step of the stepper in the Theme editor; together with `bereich`.
    public var step: Double? = nil

    /// Title in the Theme editor: shorter within the group, e.g. „Text“ instead of „Textschrift“. Messages outside
    /// the group (contrast) use the unambiguous `titelText`.
    public var editorTitle: String {
        TokenSchema.shortTitle[name].map(Localization.display) ?? titleText
    }

    /// Number with stepper: range and step are fixed.
    public var withStepper: Bool { range != nil && step != nil }

    /// Unit after the number: px, em or none.
    public var unit: String {
        if inPixels { return "px" }
        return kind == .tracking ? "em" : ""
    }

    /// Value from a number, rounded to the step's precision and with unit, e.g. 1.45 or „-0.02em“.
    public func formatted(_ number: Double) -> String {
        let places = max(0, Int((-log10(step ?? 1)).rounded(.up)))
        let factor = pow(10, Double(places))
        let rounded = (number * factor).rounded() / factor
        return Self.text(rounded == 0 ? 0 : rounded) + unit
    }

    /// The number of a value without unit.
    public func number(from value: String) -> Double? {
        var w = value.trimmingCharacters(in: .whitespaces)
        if !unit.isEmpty, w.hasSuffix(unit) { w = String(w.dropLast(unit.count)) }
        return Double(w)
    }

    /// Value from input in the number field: digits, a decimal separator (comma becomes period) and a minus where the
    /// range allows negative values; plus the unit. Empty without a digit.
    public func value(fromInput input: String) -> String {
        let number = Self.numberText(fromInput: input, negative: (range?.lowerBound ?? 0) < 0)
        return number.isEmpty ? "" : number + unit
    }

    static func numberText(fromInput input: String, negative: Bool) -> String {
        var number = "", separator = false
        let minus = negative && input.trimmingCharacters(in: .whitespaces).hasPrefix("-")
        for character in input {
            if character.isASCII, character.isNumber { number.append(character) }
            else if (character == "." || character == ","), !separator, !number.isEmpty { number.append("."); separator = true }
        }
        if number.hasSuffix(".") { number.removeLast() }
        return number.isEmpty ? "" : (minus ? "-" : "") + number
    }

    /// Group in the Theme editor (lines, corners and callouts are with the boxes, table lines with the diagrams, code colors with code).
    public var group: TokenGroup {
        if name.hasPrefix("color-chart") || name.hasPrefix("table-") { return .charts }
        if name.hasPrefix("letter-spacing") || name.hasPrefix("line-height") || name.hasPrefix("font") { return .font }
        if name.hasPrefix("size") { return .sizes }
        if name.hasPrefix("space-box") { return .boxes }
        if name.hasPrefix("space") { return .spacing }
        if name.hasPrefix("radius") || ["border-width", "line-width", "shadow-offset", "callout-style", "color-border", "color-box-border"].contains(name) { return .boxes }
        if name.hasPrefix("color-code") || name.hasPrefix("code-") || name.hasPrefix("syntax") { return .code }
        if ["info", "success", "warning", "error"].contains(where: { name.hasPrefix("color-\($0)") }) { return .boxes }
        return .colors
    }

    /// Value in px: the Theme editor shows only the number, „px“ stays fixed behind it.
    public var inPixels: Bool { [.size, .gap, .radius, .line].contains(kind) }

    /// The number of a pixel value without unit, e.g. „12“ from „12px“.
    public static func pixelCount(_ value: String) -> String {
        let w = value.trimmingCharacters(in: .whitespaces)
        return w.hasSuffix("px") ? String(w.dropLast(2)) : w
    }

    /// Pixel value from input in the number field: only digits and a decimal separator (comma becomes period);
    /// empty without a digit.
    public static func pixelValue(fromInput input: String) -> String {
        let number = numberText(fromInput: input, negative: false)
        return number.isEmpty ? "" : number + "px"
    }

    /// Value from another Token (`erbtVon`), brought into its own range – e.g. the line width
    /// at border 0 px to 1 px.
    func adjusted(_ inherited: String) -> String {
        guard check(inherited) != nil else { return inherited }
        if kind == .line, let range, let px = Double(Self.pixelCount(inherited)) {
            return Self.text(min(max(px, range.lowerBound), range.upperBound)) + "px"
        }
        return defaultValue
    }

    /// `nil` if the value is valid, otherwise a message.
    public func check(_ value: String) -> String? {
        let w = value.trimmingCharacters(in: .whitespaces)
        switch kind {
        case .color:
            return RGBColor(css: w) == nil ? L("“\(value)” is not a valid color. Allowed are #rgb, #rrggbb and rgb(r, g, b).") : nil
        case .font:
            if w.isEmpty { return L("The font value must not be empty.") }
            if w.contains(where: { ";{}<>\n\r\\".contains($0) }) { return L("The font value contains invalid characters.") }
            return nil
        case .ratio:
            return TypoScale.ratios.contains { $0.value == w } ? nil
                : L("“\(value)” is not a type scale ratio. Allowed: \(TypoScale.ratios.map(\.value).joined(separator: ", ")).")
        case .fontWeight:
            guard let z = Int(w), (100...900).contains(z), z % 100 == 0 else {
                return L("“\(value)” is not a font weight. Allowed are 100 to 900 in steps of 100.")
            }
            return nil
        case .tracking:
            let number = w == "0" ? 0 : w.hasSuffix("em") ? Double(w.dropLast(2)) : nil
            guard let number, range.map({ $0.contains(number) }) ?? true else {
                return L("“\(value)” is not an allowed letter spacing. Allowed are values in em from \(Self.text(range?.lowerBound)) to \(Self.text(range?.upperBound)), e.g. “-0.02em”.")
            }
            return nil
        case .number:
            guard let number = Double(w), range.map({ $0.contains(number) }) ?? true else {
                return L("“\(value)” is not a number from \(Self.text(range?.lowerBound)) to \(Self.text(range?.upperBound)).")
            }
            return nil
        case .line:
            guard w.wholeMatch(of: /\d+(\.\d+)?px/) != nil, let px = Double(w.dropLast(2)),
                  range.map({ $0.contains(px) }) ?? true else {
                return L("“\(value)” is not a line width from \(Self.text(range?.lowerBound))px to \(Self.text(range?.upperBound))px.")
            }
            return nil
        case .calloutStyle:
            return CalloutStyle(rawValue: w) == nil
                ? L("“\(value)” is not a callout style. Allowed: \(CalloutStyle.allCases.map(\.value).joined(separator: ", ")).") : nil
        case .selection:
            let allowed = TokenSchema.selection[name]?.map(\.value) ?? []
            return allowed.contains(w) ? nil : L("“\(value)” is not allowed. Allowed: \(allowed.joined(separator: ", ")).")
        case .size, .gap, .radius:
            guard w.wholeMatch(of: /\d+(\.\d+)?px/) != nil, let px = Double(w.dropLast(2)) else {
                return L("“\(value)” is not a pixel value such as “40px”.")
            }
            if let minimum = minimumPx, px < minimum {
                return L("At least \(String(Int(minimum)))px so it stays readable on the slide.")
            }
            if let range, px > range.upperBound {
                return L("At most \(Self.text(range.upperBound))px.")
            }
            return nil
        }
    }

    /// Number without superfluous decimal places, e.g. „1“ instead of „1.0“.
    static func text(_ number: Double?) -> String {
        guard let number else { return "" }
        return number == number.rounded() ? String(Int(number)) : String(number)
    }
}

/// Style of the callouts (ADR 0025): stripe on the left or border all around in the variant color, or neither (tinted surface only).
/// The border has the border width of the boxes: no border for Themes whose boxes have none.
public enum CalloutStyle: String, CaseIterable, Sendable {
    case stripe = "stripe", frame = "border", without = "none"

    public var value: String { rawValue }

    /// Name in the app language.
    public var name: String { let text = switch self {
        case .stripe: "Stripe"
        case .frame: "Border"
        case .without: "None"
        }
        return Localization.display(text) }
}

/// Strength of a table's lines: header row and row header thick, everything else thin – or all lines thick.
public enum TablesLineWidth: String, CaseIterable, Sendable {
    case header = "header", all = "all"

    public var value: String { rawValue }

    /// Name in the app language.
    public var name: String { Localization.display(self == .header ? "Thick header only" : "All thick") }
}

/// A pair of foreground and background Token that must keep a minimum contrast (rule „Kontrast im Theme“).
public struct ContrastPair: Equatable, Sendable {
    public let foreground: String
    public let background: String
    public let minimum: Double
    /// Gestaltungsoption that causes the pair, e.g. „Section: Dachzeile“; `nil` for pairs of the token schema.
    public var reason: String? = nil

    /// The reason in the app language: area and option translated individually.
    public var reasonText: String? {
        reason.map { $0.components(separatedBy: ": ").map(Localization.display).joined(separator: ": ") }
    }
}

/// The Tokens fixed by the app. A new Token is a new entry here –
/// Theme editor, contrast check, rule „Farben aus dem Theme“, agent tools and export all read from this table.
public enum TokenSchema {
    /// The allowed values of Tokens of kind `.auswahl`, with names for the Theme editor.
    public static var selection: [String: [(value: String, name: String)]] {
        ["table-lines-weight": TablesLineWidth.allCases.map { ($0.value, $0.name) }]
    }

    /// Title per Token for the UI (German source text). Tokens are internal (ADR 0019).
    /// Title of a Token in the app language.
    public static func titleText(_ name: String) -> String { token(name)?.titleText ?? name }

    public static let title: [String: String] = [
        "color-background": "Background",
        "color-text": "Text",
        "color-text-muted": "Secondary text",
        "color-heading": "Headings",
        "color-link": "Hyperlinks",
        "color-surface": "Surface",
        "color-accent": "Accent",
        "color-on-accent": "Text on accent",
        "color-border": "Lines",
        "color-box-border": "Box border",
        "font-body": "Text font",
        "font-heading": "Heading font",
        "font-code": "Code font",
        "font-weight-heading": "Heading weight",
        "letter-spacing-heading": "Heading letter spacing",
        "line-height-text": "Text line height",
        "line-height-heading": "Heading line height",
        "size-base": "Base size",
        "size-scale": "Ratio",
        "size-code": "Code size",
        "space-slide": "Slide padding",
        "space-block": "Block spacing",
        "space-gap": "Column gap",
        "space-box-y": "Box padding, top and bottom",
        "space-box-x": "Box padding, left and right",
        "radius": "Large corner radius",
        "radius-small": "Small corner radius",
        "border-width": "Border width",
        "line-width": "Line width",
        "shadow-offset": "Shadow offset",
        "callout-style": "Callout style",
        "table-lines-weight": "Table line weight",
        "color-code-background": "Code background",
        "color-code-text": "Code text",
        "color-code-border": "Code block border",
        "code-border-width": "Code block border width",
        "syntax-keyword": "Keywords",
        "syntax-string": "Strings",
        "syntax-number": "Numbers and constants",
        "syntax-function": "Functions and types",
        "syntax-comment": "Comments",
        "color-info": "Info",
        "color-info-surface": "Info surface",
        "color-success": "Success",
        "color-success-surface": "Success surface",
        "color-warning": "Warning",
        "color-warning-surface": "Warning surface",
        "color-error": "Error",
        "color-error-surface": "Error surface",
        "color-chart-grid": "Chart · Grid lines",
        "color-chart-border": "Chart · Border and axis",
        "color-chart-1": "Chart · Series 1",
        "color-chart-2": "Chart · Series 2",
        "color-chart-3": "Chart · Series 3",
        "color-chart-4": "Chart · Series 4",
        "color-chart-5": "Chart · Series 5",
        "color-chart-6": "Chart · Series 6",
    ]

    /// Shorter titles in the Theme editor where the group says the rest (German source text).
    public static let shortTitle: [String: String] = [
        "font-body": "Text", "font-heading": "Headings", "font-code": "Code",
        "color-code-background": "Background", "color-code-text": "Text",
        "color-code-border": "Border", "code-border-width": "Border width",
        "color-box-border": "Border", "callout-style": "Style",
        "table-lines-weight": "Table lines",
        "space-box-y": "Padding top/bottom", "space-box-x": "Padding left/right",
        "color-info-surface": "Info · Surface", "color-success-surface": "Success · Surface",
        "color-warning-surface": "Warning · Surface", "color-error-surface": "Error · Surface",
        "color-chart-grid": "Grid lines", "color-chart-border": "Border and axis",
        "color-chart-1": "Series 1", "color-chart-2": "Series 2", "color-chart-3": "Series 3",
        "color-chart-4": "Series 4", "color-chart-5": "Series 5", "color-chart-6": "Series 6",
    ]

    public static let version = 1

    /// Default for new Themes: the bundled fonts (ADR 0078), with the system font as fallback.
    private static let systemFont = "\"Inter\", system-ui, -apple-system, sans-serif"

    public static let tokens: [TokenDefinition] = [
        .init(name: "color-background", kind: .color, description: "", defaultValue: "#ffffff", minimumPx: nil),
        .init(name: "color-text", kind: .color, description: "Body text, lists and tables", defaultValue: "#1b1b1f", minimumPx: nil),
        .init(name: "color-text-muted", kind: .color, description: "Subtitles and sources", defaultValue: "#4a4a55", minimumPx: nil),
        .init(name: "color-heading", kind: .color, description: "Slide titles and subheadings", defaultValue: "#0b2e59", minimumPx: nil),
        .init(name: "color-link", kind: .color, description: "", defaultValue: "#0a58ca", minimumPx: nil),
        .init(name: "color-surface", kind: .color, description: "Boxes and table headers", defaultValue: "#f2f4f7", minimumPx: nil),
        .init(name: "color-accent", kind: .color, description: "Title slide, section, statement and <mark>", defaultValue: "#0b5cad", minimumPx: nil),
        .init(name: "color-on-accent", kind: .color, description: "", defaultValue: "#ffffff", minimumPx: nil),
        .init(name: "color-border", kind: .color, description: "Arrows in flows and lines of hierarchies", defaultValue: "#4a4a55", minimumPx: nil,
              inheritsOf: "color-text-muted"),
        .init(name: "color-box-border", kind: .color, description: "Boxes, flows, groups and hierarchies", defaultValue: "#4a4a55", minimumPx: nil,
              inheritsOf: "color-border"),
        .init(name: "font-body", kind: .font, description: "", defaultValue: systemFont, minimumPx: nil),
        .init(name: "font-heading", kind: .font, description: "", defaultValue: systemFont, minimumPx: nil),
        .init(name: "font-code", kind: .font, description: "", defaultValue: "\"JetBrains Mono\", ui-monospace, Menlo, monospace", minimumPx: nil),
        .init(name: "font-weight-heading", kind: .fontWeight, description: "", defaultValue: "700", minimumPx: nil),
        .init(name: "letter-spacing-heading", kind: .tracking, description: "Negative values move letters closer", defaultValue: "0em", minimumPx: nil,
              range: -0.1...0.2, step: 0.01),
        .init(name: "line-height-heading", kind: .number, description: "", defaultValue: "1.15", minimumPx: nil,
              range: 0.9...1.6, step: 0.05),
        .init(name: "line-height-text", kind: .number, description: "As a multiple of the font size", defaultValue: "1.4", minimumPx: nil,
              range: 1.2...2.0, step: 0.05),
        .init(name: "size-base", kind: .size, description: "Body text (MD); all levels build on it", defaultValue: "40px", minimumPx: 24,
              range: 24...72, step: 1),
        .init(name: "size-scale", kind: .ratio, description: "Each level is larger than the previous one by this factor", defaultValue: "1.333", minimumPx: nil),
        .init(name: "size-code", kind: .number, description: "Relative to the text, never below 24 px", defaultValue: "1", minimumPx: nil,
              range: 0.6...1.0, step: 0.05),
        .init(name: "space-slide", kind: .gap, description: "On all four sides", defaultValue: "96px", minimumPx: 0,
              range: 0...240, step: 4),
        .init(name: "space-block", kind: .gap, description: "Between paragraphs, lists, code and tables", defaultValue: "32px", minimumPx: 0,
              range: 0...120, step: 4),
        .init(name: "space-gap", kind: .gap, description: "Between columns and the boxes of flows and groups", defaultValue: "48px", minimumPx: 0,
              range: 0...160, step: 4),
        .init(name: "space-box-y", kind: .gap, description: "Inside the boxes of flows, groups, hierarchies, matrices and boxes", defaultValue: "16px", minimumPx: 0,
              range: 0...80, step: 2),
        .init(name: "space-box-x", kind: .gap, description: "Inside the boxes of flows, groups, hierarchies, matrices and boxes", defaultValue: "32px", minimumPx: 0,
              range: 0...120, step: 2),
        .init(name: "radius", kind: .radius, description: "Boxes, callouts and code blocks", defaultValue: "12px", minimumPx: 0,
              range: 0...64, step: 2),
        .init(name: "radius-small", kind: .radius, description: "Inline code and <mark>", defaultValue: "6px", minimumPx: 0,
              range: 0...32, step: 1),
        .init(name: "border-width", kind: .line, description: "Boxes and callouts; at 0 only the surface sets them apart", defaultValue: "3px", minimumPx: nil,
              range: 0...10, step: 1),
        .init(name: "line-width", kind: .line, description: "At least 1 px, the lines show the structure", defaultValue: "3px", minimumPx: nil,
              range: 1...10, inheritsOf: "border-width", step: 1),
        .init(name: "shadow-offset", kind: .gap, description: "Hard shadow in the border colour under boxes, flows, groups and callouts with a border; none at 0", defaultValue: "0px", minimumPx: 0,
              range: 0...16, step: 1),
        .init(name: "color-code-background", kind: .color, description: "", defaultValue: "#f2f4f7", minimumPx: nil,
              inheritsOf: "color-surface"),
        .init(name: "color-code-text", kind: .color, description: "", defaultValue: "#1b1b1f", minimumPx: nil,
              inheritsOf: "color-text"),
        .init(name: "color-code-border", kind: .color, description: "", defaultValue: "#4a4a55", minimumPx: nil,
              inheritsOf: "color-box-border"),
        .init(name: "code-border-width", kind: .line, description: "No border at 0", defaultValue: "0px", minimumPx: nil,
              range: 0...10, step: 1),
        .init(name: "syntax-keyword", kind: .color, description: "e.g. let, func, return", defaultValue: "#7b2bb0", minimumPx: nil),
        .init(name: "syntax-string", kind: .color, description: "Text in quotation marks", defaultValue: "#1e6b30", minimumPx: nil),
        .init(name: "syntax-number", kind: .color, description: "e.g. 42, true, nil", defaultValue: "#8a4b00", minimumPx: nil),
        .init(name: "syntax-function", kind: .color, description: "", defaultValue: "#0b55a8", minimumPx: nil),
        .init(name: "syntax-comment", kind: .color, description: "Also italic", defaultValue: "#5b6270", minimumPx: nil),
        .init(name: "callout-style", kind: .calloutStyle, description: "", defaultValue: CalloutStyle.stripe.value, minimumPx: nil),
        .init(name: "color-info", kind: .color, description: "", defaultValue: "#1f6feb", minimumPx: nil),
        .init(name: "color-info-surface", kind: .color, description: "", defaultValue: "#f2f4f7", minimumPx: nil,
              inheritsOf: "color-surface"),
        .init(name: "color-success", kind: .color, description: "", defaultValue: "#1a7f37", minimumPx: nil),
        .init(name: "color-success-surface", kind: .color, description: "", defaultValue: "#f2f4f7", minimumPx: nil,
              inheritsOf: "color-surface"),
        .init(name: "color-warning", kind: .color, description: "", defaultValue: "#9a6700", minimumPx: nil),
        .init(name: "color-warning-surface", kind: .color, description: "", defaultValue: "#f2f4f7", minimumPx: nil,
              inheritsOf: "color-surface"),
        .init(name: "color-error", kind: .color, description: "", defaultValue: "#cf222e", minimumPx: nil),
        .init(name: "color-error-surface", kind: .color, description: "", defaultValue: "#f2f4f7", minimumPx: nil,
              inheritsOf: "color-surface"),
        // Diagrams (ADR 0045): without their own value they look as before.
        .init(name: "color-chart-grid", kind: .color, description: "Lines behind the values and between table rows; you choose their shape in charts under Layouts in the Charts area",
              defaultValue: "#4a4a55", minimumPx: nil, inheritsOf: "color-box-border"),
        .init(name: "color-chart-border", kind: .color, description: "Bars, segments, legend, zero line and the border of tables",
              defaultValue: "#4a4a55", minimumPx: nil, inheritsOf: "color-box-border"),
        .init(name: "color-chart-1", kind: .color, description: "Order of the colors in every chart, per part in a donut",
              defaultValue: "#0b5cad", minimumPx: nil, inheritsOf: "color-accent"),
        .init(name: "color-chart-2", kind: .color, description: "", defaultValue: "#1b1b1f", minimumPx: nil, inheritsOf: "color-text"),
        .init(name: "color-chart-3", kind: .color, description: "", defaultValue: "#1f6feb", minimumPx: nil, inheritsOf: "color-info"),
        .init(name: "color-chart-4", kind: .color, description: "", defaultValue: "#1a7f37", minimumPx: nil, inheritsOf: "color-success"),
        .init(name: "color-chart-5", kind: .color, description: "", defaultValue: "#9a6700", minimumPx: nil, inheritsOf: "color-warning"),
        .init(name: "color-chart-6", kind: .color, description: "", defaultValue: "#cf222e", minimumPx: nil, inheritsOf: "color-error"),
        .init(name: "table-lines-weight", kind: .selection, description: "", defaultValue: TablesLineWidth.header.value, minimumPx: nil),
    ]

    public static let contrastPairs: [ContrastPair] = [
        .init(foreground: "color-text", background: "color-background", minimum: 4.5),
        .init(foreground: "color-text-muted", background: "color-background", minimum: 4.5),
        .init(foreground: "color-link", background: "color-background", minimum: 4.5),
        .init(foreground: "color-text", background: "color-surface", minimum: 4.5),
        .init(foreground: "color-link", background: "color-surface", minimum: 4.5),
        // Headings are always large type on the slide (WCAG 1.4.3: 3 : 1).
        .init(foreground: "color-heading", background: "color-background", minimum: 3),
        .init(foreground: "color-on-accent", background: "color-accent", minimum: 4.5),
        // Borders, arrows and lines carry meaning: 3 : 1 against the background (WCAG 1.4.11).
        .init(foreground: "color-border", background: "color-background", minimum: 3),
        // Code blocks sit on their own background.
        .init(foreground: "color-code-text", background: "color-code-background", minimum: 4.5),
        .init(foreground: "syntax-keyword", background: "color-code-background", minimum: 4.5),
        .init(foreground: "syntax-string", background: "color-code-background", minimum: 4.5),
        .init(foreground: "syntax-number", background: "color-code-background", minimum: 4.5),
        .init(foreground: "syntax-function", background: "color-code-background", minimum: 4.5),
        .init(foreground: "syntax-comment", background: "color-code-background", minimum: 4.5),
    ] + ["info", "success", "warning", "error"].flatMap { v in
        // Tinted callouts: text, links and headings as usual, stripe 3 : 1 against the surface.
        [ContrastPair(foreground: "color-text", background: "color-\(v)-surface", minimum: 4.5),
         ContrastPair(foreground: "color-link", background: "color-\(v)-surface", minimum: 4.5),
         ContrastPair(foreground: "color-heading", background: "color-\(v)-surface", minimum: 3),
         ContrastPair(foreground: "color-\(v)", background: "color-\(v)-surface", minimum: 3)]
    }

    public static func token(_ name: String) -> TokenDefinition? {
        tokens.first { $0.name == name }
    }
}

/// The appearance of a deck: values for the token schema.
/// Missing or invalid values are replaced by the default value.
public struct Theme: Equatable, Hashable, Sendable, Codable {
    /// Fixed identifier in the Theme library; stays the same on rename.
    public var identifier: String
    /// Increases on every save to the library; basis for „Theme-Update verfügbar“.
    public var version: Int
    public var name: String
    /// Schema version with which the Theme was last saved.
    public var schemaVersion: Int
    /// Values by Token name (without leading `--`).
    public var values: [String: String]
    /// Chosen Gestaltungsoptionen by name (ADR 0009); missing ones apply with their default value.
    public var designValues: [String: String]
    /// The Vorlagen's own backgrounds by Gestaltungsoption, e.g. `title-background` (ADR 0012).
    /// Apply only if the option „Eigene Farbe“ or „Verlauf“ is chosen.
    public var backgrounds: [String: Background] = [:]
    /// Background images per area (Gestaltungsoption, e.g. `title-background`) as JPEG (ADR 0028). Not in the JSON:
    /// they live in the library next to `themes.json` and in the deck package under `theme-images/`.
    public var images: [String: Data] = [:]

    public init(name: String, values: [String: String] = [:], design: [String: String] = [:],
                identifier: String = UUID().uuidString, version: Int = 1, schemaVersion: Int = TokenSchema.version) {
        self.name = name
        self.values = values
        self.designValues = design
        self.identifier = identifier
        self.version = version
        self.schemaVersion = schemaVersion
    }

    /// Theme that is a fixed part of the app; not editable, not deletable.
    /// Only „Standard“ has tinted callout surfaces; other Themes take over the surface without their own value.
    public static let standard = Theme(name: "Standard", values: [
        "color-info-surface": "#e8f0fe", "color-success-surface": "#e6f4ea",
        "color-warning-surface": "#fff4d6", "color-error-surface": "#fdecea",
    ], identifier: ThemeLibrary.standardIdentifier)

    /// Renamed Tokens: old name → new name. Adopted on load, provided the new one is missing.
    static let renamed = ["space": "space-slide"]

    private enum Key: String, CodingKey { case identifier, version, name, schemaVersion, values, design, backgrounds }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(identifier, forKey: .identifier)
        try c.encode(version, forKey: .version)
        try c.encode(name, forKey: .name)
        try c.encode(schemaVersion, forKey: .schemaVersion)
        try c.encode(values, forKey: .values)
        if !designValues.isEmpty { try c.encode(designValues, forKey: .design) }
        if !backgrounds.isEmpty { try c.encode(backgrounds, forKey: .backgrounds) }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        name = try c.decode(String.self, forKey: .name)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? TokenSchema.version
        var read = try c.decodeIfPresent([String: String].self, forKey: .values) ?? [:]
        TypoScale.calculateIndividualSizesFor(&read)
        for (alt, new) in Self.renamed {
            if let value = read.removeValue(forKey: alt), read[new] == nil { read[new] = value }
        }
        values = read
        var design = try c.decodeIfPresent([String: String].self, forKey: .design) ?? [:]
        // Former option „section-kicker“ (color or code font in one) split into color and font.
        if let alt = design.removeValue(forKey: "section-kicker") {
            if alt == "accent", design["section-kicker-color"] == nil { design["section-kicker-color"] = "accent" }
            if alt == "code", design["section-kicker-font"] == nil { design["section-kicker-font"] = "code" }
        }
        // The divider line between columns no longer exists (ADR 0021).
        design["split-divider"] = nil
        // „Text auf Hintergrundbild“ (box or veil) is replaced: dimming the image is the default (ADR 0029).
        for prefix in ["title", "section", "statement"] { design["\(prefix)-image-text"] = nil }
        // Title sizes as size steps (ADR 0018).
        for name in ["title-size", "content-title-size", "section-size", "statement-size"] {
            if let alt = design[name], let step = ["m": "2xl", "l": "3xl", "xl": "4xl"][alt] { design[name] = step }
        }
        designValues = design
        backgrounds = try c.decodeIfPresent([String: Background].self, forKey: .backgrounds) ?? [:]
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        if let k = try c.decodeIfPresent(String.self, forKey: .identifier) {
            identifier = k
        } else if name == "Standard" && values.isEmpty {
            identifier = ThemeLibrary.standardIdentifier
        } else {
            // Theme from before the library: stable identifier from the name.
            identifier = "import-" + Deck.unified(name)
        }
    }

    /// The effective value of a Token: its own if valid, otherwise the default value.
    public func value(_ token: String) -> String {
        guard let definition = TokenSchema.token(token) else { return values[token] ?? "" }
        if let own = values[token], definition.check(own) == nil {
            return own.trimmingCharacters(in: .whitespaces)
        }
        if let inherits = definition.inheritsOf { return definition.adjusted(value(inherits)) }
        return definition.defaultValue
    }

    /// All Tokens as CSS variables, in schema order, plus the size steps of the type scale (ADR 0018).
    public var css: String {
        var lines = TokenSchema.tokens.map { "  --\($0.name): \(value($0.name));" }
        lines += SizeStep.allCases.map { "  \($0.token): \(TypoScale.px(size($0)));" }
        return ":root {\n" + lines.joined(separator: "\n") + "\n}"
    }

    /// Dark Theme: light text on a dark background – background closer to black than to white.
    public var isDark: Bool {
        guard let reason = RGBColor(css: value("color-background")) else { return false }
        return reason.contrast(to: RGBColor(red: 0, green: 0, blue: 0)) < reason.contrast(to: RGBColor(red: 255, green: 255, blue: 255))
    }

    /// Below this margin (in pixels) the content sits so close to the edge that projectors can crop it.
    public static let minimumMargin = 32.0

    /// The slide margin is narrower than the minimum margin: the editor points this out, it is not a block.
    public var slideMarginToNarrow: Bool { (Double(value("space-slide").dropLast(2)) ?? 96) < Self.minimumMargin }

    /// Size of code in running text: `size-code` times the text size, never below 24 px (as in the slide's stylesheet).
    public var codeSize: (px: Double, atMinimum: Bool) {
        let requested = size(.md) * (Double(value("size-code")) ?? 1)
        return (max(TypoScale.minimumSize, requested), requested < TypoScale.minimumSize)
    }

    /// Size of a step in slide pixels: base size × ratio^exponent, never below 24 px.
    public func size(_ step: SizeStep) -> Double {
        let basis = Double(value("size-base").dropLast(2)) ?? 40
        let factor = TypoScale.ratios.first { $0.value == value("size-scale") }?.factor ?? 4.0 / 3.0
        return max(TypoScale.minimumSize, basis * pow(factor, Double(step.exponent)))
    }
}

/// Step of the type scale in T-shirt size (ADR 0018). In slides as class `size-…`, the Token behind it is internal (ADR 0019).
/// A step belongs to no HTML element; which step text and headings get is determined by the scaffold.
public enum SizeStep: String, CaseIterable, Sendable {
    case sm, md, lg, xl, xxl = "2xl", xxxl = "3xl", xxxxl = "4xl"

    /// Power of the ratio: `md` is the base size.
    var exponent: Int { Self.allCases.firstIndex(of: self)! - 1 }

    public var token: String { "--size-\(rawValue)" }
    public var className: String { "size-\(rawValue)" }
    /// Short name in the UI, e.g. „2XL“.
    public var display: String { rawValue.uppercased() }

    /// Step shifted by `schritte`, limited to the scale and never below `untergrenze`.
    func moved(`for` steps: Int, lowerBound: SizeStep = .sm) -> SizeStep {
        let all = Self.allCases
        let index = min(max(all.firstIndex(of: self)! + steps, all.firstIndex(of: lowerBound)!), all.count - 1)
        return all[index]
    }

    /// Former size Tokens in slides (ADR 0010) → steps.
    static let earlierTokens = ["--size-text": "--size-md", "--size-h3": "--size-lg", "--size-h2": "--size-xl", "--size-h1": "--size-2xl"]
}

/// Type scale (ADR 0010): font sizes from base size and ratio.
public enum TypoScale {
    public struct Ratio: Equatable, Sendable {
        public let value: String
        public let name: String
        public let factor: Double

    }

    /// No step lies below it: text on slides stays legible from a distance.
    public static let minimumSize = 24.0

    /// Named by effect, not by musical intervals (ADR 0018).
    public static var ratios: [Ratio] {
        [
            .init(value: "1.2", name: Localization.display("Subtle"), factor: 1.2),
            .init(value: "1.25", name: Localization.display("Balanced"), factor: 1.25),
            .init(value: "1.333", name: Localization.display("Clear"), factor: 4.0 / 3.0),
            .init(value: "1.5", name: Localization.display("Strong"), factor: 1.5),
        ]
    }

    /// Pixel value with at most one decimal place, without „.0“.
    public static func px(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        return rounded == rounded.rounded() ? "\(Int(rounded))px" : "\(rounded)px"
    }

    /// The ratio closest to (Folientitel / text)^(1/3).
    static func nextRatio(text: Double, h1: Double) -> String {
        let target = pow(h1 / text, 1.0 / 3.0)
        return ratios.min { abs($0.factor - target) < abs($1.factor - target) }!.value
    }

    /// Converts Themes with the former individual sizes (`size-text`, `size-h1` …) into base size and ratio.
    static func calculateIndividualSizesFor(_ values: inout [String: String]) {
        let alt = ["size-text", "size-h1", "size-h2", "size-h3"]
        guard alt.contains(where: { values[$0] != nil }) else { return }
        func px(_ name: String, _ standard: Double) -> Double {
            values[name].flatMap { w in w.hasSuffix("px") ? Double(w.dropLast(2).trimmingCharacters(in: .whitespaces)) : nil } ?? standard
        }
        let text = px("size-text", 40), h1 = px("size-h1", 88)
        if values["size-text"] != nil, values["size-base"] == nil { values["size-base"] = Self.px(text) }
        if values["size-scale"] == nil { values["size-scale"] = nextRatio(text: text, h1: h1) }
        for name in alt { values[name] = nil }
    }
}
