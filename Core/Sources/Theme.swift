import Foundation

/// A Token of the token schema: a named design value with default value and check rule.
public struct TokenDefinition: Equatable, Sendable {
    public enum Art: String, Sendable {
        case farbe, schrift, groesse, abstand, radius, verhaeltnis
        /// Font weight 100–900 in steps of one hundred.
        case schriftstaerke
        /// Letter spacing in `em`, e.g. `-0.02em`.
        case laufweite
        /// Number without unit in the allowed `bereich`, e.g. line height or factor.
        case zahl
        /// Stroke width in px in the allowed `bereich`.
        case linie
        /// Style of the callouts: only the values of `CalloutStil`.
        case calloutstil
        /// One of a few options that `TokenSchema.auswahl` names for the Token (tables).
        case auswahl
    }

    public let name: String
    public let art: Art
    public let beschreibung: String
    /// Description in the app language.
    public var beschreibungText: String { Lokalisierung.anzeige(beschreibung) }
    /// Title in the app language – this is how the UI names the Token, never by its name (ADR 0019).
    public var titelText: String { Lokalisierung.anzeige(TokenSchema.titel[name] ?? name) }
    public let standardwert: String
    /// Lower bound in px for sizes and spacing.
    public let minimumPx: Double?
    /// Allowed range for number, letter spacing (in em) and line (in px).
    public var bereich: ClosedRange<Double>? = nil
    /// Without its own value, this Token's value applies – so the look of existing Themes stays the same.
    public var erbtVon: String? = nil
    /// Step of the stepper in the Theme editor; together with `bereich`.
    public var schritt: Double? = nil

    /// Title in the Theme editor: shorter within the group, e.g. „Text“ instead of „Textschrift“. Messages outside
    /// the group (contrast) use the unambiguous `titelText`.
    public var editorTitel: String {
        TokenSchema.kurztitel[name].map(Lokalisierung.anzeige) ?? titelText
    }

    /// Number with stepper: range and step are fixed.
    public var mitStepper: Bool { bereich != nil && schritt != nil }

    /// Unit after the number: px, em or none.
    public var einheit: String {
        if inPixeln { return "px" }
        return art == .laufweite ? "em" : ""
    }

    /// Value from a number, rounded to the step's precision and with unit, e.g. 1.45 or „-0.02em“.
    public func formatiert(_ zahl: Double) -> String {
        let stellen = max(0, Int((-log10(schritt ?? 1)).rounded(.up)))
        let faktor = pow(10, Double(stellen))
        let gerundet = (zahl * faktor).rounded() / faktor
        return Self.text(gerundet == 0 ? 0 : gerundet) + einheit
    }

    /// The number of a value without unit.
    public func zahl(aus wert: String) -> Double? {
        var w = wert.trimmingCharacters(in: .whitespaces)
        if !einheit.isEmpty, w.hasSuffix(einheit) { w = String(w.dropLast(einheit.count)) }
        return Double(w)
    }

    /// Value from input in the number field: digits, a decimal separator (comma becomes period) and a minus where the
    /// range allows negative values; plus the unit. Empty without a digit.
    public func wert(ausEingabe eingabe: String) -> String {
        let zahl = Self.zahlText(ausEingabe: eingabe, negativ: (bereich?.lowerBound ?? 0) < 0)
        return zahl.isEmpty ? "" : zahl + einheit
    }

    static func zahlText(ausEingabe eingabe: String, negativ: Bool) -> String {
        var zahl = "", trenner = false
        let minus = negativ && eingabe.trimmingCharacters(in: .whitespaces).hasPrefix("-")
        for zeichen in eingabe {
            if zeichen.isASCII, zeichen.isNumber { zahl.append(zeichen) }
            else if (zeichen == "." || zeichen == ","), !trenner, !zahl.isEmpty { zahl.append("."); trenner = true }
        }
        if zahl.hasSuffix(".") { zahl.removeLast() }
        return zahl.isEmpty ? "" : (minus ? "-" : "") + zahl
    }

    /// Group in the Theme editor (lines, corners and callouts are with the boxes, table lines with the diagrams, code colors with code).
    public var gruppe: TokenGruppe {
        if name.hasPrefix("color-chart") || name.hasPrefix("table-") { return .diagramme }
        if name.hasPrefix("letter-spacing") || name.hasPrefix("line-height") || name.hasPrefix("font") { return .schrift }
        if name.hasPrefix("size") { return .groessen }
        if name.hasPrefix("space-box") { return .kaesten }
        if name.hasPrefix("space") { return .abstaende }
        if name.hasPrefix("radius") || ["border-width", "line-width", "shadow-offset", "callout-style", "color-border", "color-box-border"].contains(name) { return .kaesten }
        if name.hasPrefix("color-code") || name.hasPrefix("code-") || name.hasPrefix("syntax") { return .code }
        if ["info", "success", "warning", "error"].contains(where: { name.hasPrefix("color-\($0)") }) { return .kaesten }
        return .farben
    }

    /// Value in px: the Theme editor shows only the number, „px“ stays fixed behind it.
    public var inPixeln: Bool { [.groesse, .abstand, .radius, .linie].contains(art) }

    /// The number of a pixel value without unit, e.g. „12“ from „12px“.
    public static func pixelzahl(_ wert: String) -> String {
        let w = wert.trimmingCharacters(in: .whitespaces)
        return w.hasSuffix("px") ? String(w.dropLast(2)) : w
    }

    /// Pixel value from input in the number field: only digits and a decimal separator (comma becomes period);
    /// empty without a digit.
    public static func pixelwert(ausEingabe eingabe: String) -> String {
        let zahl = zahlText(ausEingabe: eingabe, negativ: false)
        return zahl.isEmpty ? "" : zahl + "px"
    }

    /// Value from another Token (`erbtVon`), brought into its own range – e.g. the line width
    /// at border 0 px to 1 px.
    func angepasst(_ geerbt: String) -> String {
        guard pruefe(geerbt) != nil else { return geerbt }
        if art == .linie, let bereich, let px = Double(Self.pixelzahl(geerbt)) {
            return Self.text(min(max(px, bereich.lowerBound), bereich.upperBound)) + "px"
        }
        return standardwert
    }

    /// `nil` if the value is valid, otherwise a message.
    public func pruefe(_ wert: String) -> String? {
        let w = wert.trimmingCharacters(in: .whitespaces)
        switch art {
        case .farbe:
            return Farbe(css: w) == nil ? L("„\(wert)“ ist keine gültige Farbe. Erlaubt sind #rgb, #rrggbb und rgb(r, g, b).") : nil
        case .schrift:
            if w.isEmpty { return L("Die Schriftangabe darf nicht leer sein.") }
            if w.contains(where: { ";{}<>\n\r\\".contains($0) }) { return L("Die Schriftangabe enthält unzulässige Zeichen.") }
            return nil
        case .verhaeltnis:
            return TypoSkala.verhaeltnisse.contains { $0.wert == w } ? nil
                : L("„\(wert)“ ist kein Verhältnis der Typo-Skala. Erlaubt: \(TypoSkala.verhaeltnisse.map(\.wert).joined(separator: ", ")).")
        case .schriftstaerke:
            guard let z = Int(w), (100...900).contains(z), z % 100 == 0 else {
                return L("„\(wert)“ ist keine Schriftstärke. Erlaubt sind 100 bis 900 in Hunderterschritten.")
            }
            return nil
        case .laufweite:
            let zahl = w == "0" ? 0 : w.hasSuffix("em") ? Double(w.dropLast(2)) : nil
            guard let zahl, bereich.map({ $0.contains(zahl) }) ?? true else {
                return L("„\(wert)“ ist keine erlaubte Laufweite. Erlaubt sind Werte in em von \(Self.text(bereich?.lowerBound)) bis \(Self.text(bereich?.upperBound)), z. B. „-0.02em“.")
            }
            return nil
        case .zahl:
            guard let zahl = Double(w), bereich.map({ $0.contains(zahl) }) ?? true else {
                return L("„\(wert)“ ist keine Zahl von \(Self.text(bereich?.lowerBound)) bis \(Self.text(bereich?.upperBound)).")
            }
            return nil
        case .linie:
            guard w.wholeMatch(of: /\d+(\.\d+)?px/) != nil, let px = Double(w.dropLast(2)),
                  bereich.map({ $0.contains(px) }) ?? true else {
                return L("„\(wert)“ ist keine Strichstärke von \(Self.text(bereich?.lowerBound))px bis \(Self.text(bereich?.upperBound))px.")
            }
            return nil
        case .calloutstil:
            return CalloutStil(rawValue: w) == nil
                ? L("„\(wert)“ ist kein Callout-Stil. Erlaubt: \(CalloutStil.allCases.map(\.wert).joined(separator: ", ")).") : nil
        case .auswahl:
            let erlaubt = TokenSchema.auswahl[name]?.map(\.wert) ?? []
            return erlaubt.contains(w) ? nil : L("„\(wert)“ ist nicht erlaubt. Erlaubt: \(erlaubt.joined(separator: ", ")).")
        case .groesse, .abstand, .radius:
            guard w.wholeMatch(of: /\d+(\.\d+)?px/) != nil, let px = Double(w.dropLast(2)) else {
                return L("„\(wert)“ ist keine Pixelangabe wie „40px“.")
            }
            if let minimum = minimumPx, px < minimum {
                return L("Mindestens \(String(Int(minimum)))px, damit es auf der Folie lesbar bleibt.")
            }
            if let bereich, px > bereich.upperBound {
                return L("Höchstens \(Self.text(bereich.upperBound))px.")
            }
            return nil
        }
    }

    /// Number without superfluous decimal places, e.g. „1“ instead of „1.0“.
    static func text(_ zahl: Double?) -> String {
        guard let zahl else { return "" }
        return zahl == zahl.rounded() ? String(Int(zahl)) : String(zahl)
    }
}

/// Style of the callouts (ADR 0025): stripe on the left or border all around in the variant color, or neither (tinted surface only).
/// The border has the border width of the boxes: no border for Themes whose boxes have none.
public enum CalloutStil: String, CaseIterable, Sendable {
    case streifen = "stripe", rahmen = "border", ohne = "none"

    public var wert: String { rawValue }

    /// Name in the app language.
    public var name: String { let text = switch self {
        case .streifen: "Streifen"
        case .rahmen: "Rahmen"
        case .ohne: "Ohne"
        }
        return Lokalisierung.anzeige(text) }
}

/// Strength of a table's lines: header row and row header thick, everything else thin – or all lines thick.
public enum TabellenLinienstaerke: String, CaseIterable, Sendable {
    case kopf = "header", alle = "all"

    public var wert: String { rawValue }

    /// Name in the app language.
    public var name: String { Lokalisierung.anzeige(self == .kopf ? "Nur Kopf dick" : "Alle dick") }
}

/// A pair of foreground and background Token that must keep a minimum contrast (rule „Kontrast im Theme“).
public struct Kontrastpaar: Equatable, Sendable {
    public let vordergrund: String
    public let hintergrund: String
    public let minimum: Double
    /// Gestaltungsoption that causes the pair, e.g. „Section: Dachzeile“; `nil` for pairs of the token schema.
    public var grund: String? = nil

    /// The reason in the app language: area and option translated individually.
    public var grundText: String? {
        grund.map { $0.components(separatedBy: ": ").map(Lokalisierung.anzeige).joined(separator: ": ") }
    }
}

/// The Tokens fixed by the app. A new Token is a new entry here –
/// Theme editor, contrast check, rule „Farben aus dem Theme“, agent tools and export all read from this table.
public enum TokenSchema {
    /// The allowed values of Tokens of kind `.auswahl`, with names for the Theme editor.
    public static var auswahl: [String: [(wert: String, name: String)]] {
        ["table-lines-weight": TabellenLinienstaerke.allCases.map { ($0.wert, $0.name) }]
    }

    /// Title per Token for the UI (German source text). Tokens are internal (ADR 0019).
    /// Title of a Token in the app language.
    public static func titelText(_ name: String) -> String { token(name)?.titelText ?? name }

    public static let titel: [String: String] = [
        "color-background": "Hintergrund",
        "color-text": "Text",
        "color-text-muted": "Nebentext",
        "color-heading": "Überschriften",
        "color-link": "Hyperlinks",
        "color-surface": "Fläche",
        "color-accent": "Akzent",
        "color-on-accent": "Text auf Akzent",
        "color-border": "Linien",
        "color-box-border": "Rahmen von Kästen",
        "font-body": "Textschrift",
        "font-heading": "Überschriftenschrift",
        "font-code": "Code-Schrift",
        "font-weight-heading": "Stärke der Überschriften",
        "letter-spacing-heading": "Laufweite der Überschriften",
        "line-height-text": "Zeilenhöhe Text",
        "line-height-heading": "Zeilenhöhe Überschriften",
        "size-base": "Grundgröße",
        "size-scale": "Verhältnis",
        "size-code": "Codegröße",
        "space-slide": "Folienrand",
        "space-block": "Blockabstand",
        "space-gap": "Spaltenabstand",
        "space-box-y": "Innenabstand der Kästen, oben und unten",
        "space-box-x": "Innenabstand der Kästen, links und rechts",
        "radius": "Großer Eckenradius",
        "radius-small": "Kleiner Eckenradius",
        "border-width": "Rahmenstärke",
        "line-width": "Linienstärke",
        "shadow-offset": "Schattenversatz",
        "callout-style": "Callout-Stil",
        "table-lines-weight": "Linienstärke der Tabellen",
        "color-code-background": "Code-Hintergrund",
        "color-code-text": "Code-Text",
        "color-code-border": "Rahmen von Code-Blöcken",
        "code-border-width": "Rahmenstärke von Code-Blöcken",
        "syntax-keyword": "Schlüsselwörter",
        "syntax-string": "Zeichenketten",
        "syntax-number": "Zahlen und Konstanten",
        "syntax-function": "Funktionen und Typen",
        "syntax-comment": "Kommentare",
        "color-info": "Info",
        "color-info-surface": "Info-Fläche",
        "color-success": "Erfolg",
        "color-success-surface": "Erfolgsfläche",
        "color-warning": "Warnung",
        "color-warning-surface": "Warnfläche",
        "color-error": "Fehler",
        "color-error-surface": "Fehlerfläche",
        "color-chart-grid": "Diagramm · Hilfslinien",
        "color-chart-border": "Diagramm · Rahmen und Achse",
        "color-chart-1": "Diagramm · Reihe 1",
        "color-chart-2": "Diagramm · Reihe 2",
        "color-chart-3": "Diagramm · Reihe 3",
        "color-chart-4": "Diagramm · Reihe 4",
        "color-chart-5": "Diagramm · Reihe 5",
        "color-chart-6": "Diagramm · Reihe 6",
    ]

    /// Shorter titles in the Theme editor where the group says the rest (German source text).
    public static let kurztitel: [String: String] = [
        "font-body": "Text", "font-heading": "Überschriften", "font-code": "Code",
        "color-code-background": "Hintergrund", "color-code-text": "Text",
        "color-code-border": "Rahmen", "code-border-width": "Rahmenstärke",
        "color-box-border": "Rahmen", "callout-style": "Stil",
        "table-lines-weight": "Tabellenlinien",
        "space-box-y": "Innenabstand oben/unten", "space-box-x": "Innenabstand links/rechts",
        "color-info-surface": "Info · Fläche", "color-success-surface": "Erfolg · Fläche",
        "color-warning-surface": "Warnung · Fläche", "color-error-surface": "Fehler · Fläche",
        "color-chart-grid": "Hilfslinien", "color-chart-border": "Rahmen und Achse",
        "color-chart-1": "Reihe 1", "color-chart-2": "Reihe 2", "color-chart-3": "Reihe 3",
        "color-chart-4": "Reihe 4", "color-chart-5": "Reihe 5", "color-chart-6": "Reihe 6",
    ]

    public static let version = 1

    /// Default for new Themes: the bundled fonts (ADR 0078), with the system font as fallback.
    private static let systemschrift = "\"Inter\", system-ui, -apple-system, sans-serif"

    public static let tokens: [TokenDefinition] = [
        .init(name: "color-background", art: .farbe, beschreibung: "", standardwert: "#ffffff", minimumPx: nil),
        .init(name: "color-text", art: .farbe, beschreibung: "Fließtext, Listen und Tabellen", standardwert: "#1b1b1f", minimumPx: nil),
        .init(name: "color-text-muted", art: .farbe, beschreibung: "Untertitel und Quellen", standardwert: "#4a4a55", minimumPx: nil),
        .init(name: "color-heading", art: .farbe, beschreibung: "Folientitel und Zwischenüberschriften", standardwert: "#0b2e59", minimumPx: nil),
        .init(name: "color-link", art: .farbe, beschreibung: "", standardwert: "#0a58ca", minimumPx: nil),
        .init(name: "color-surface", art: .farbe, beschreibung: "Kästen und Tabellenköpfe", standardwert: "#f2f4f7", minimumPx: nil),
        .init(name: "color-accent", art: .farbe, beschreibung: "Titelfolie, Section, Statement und <mark>", standardwert: "#0b5cad", minimumPx: nil),
        .init(name: "color-on-accent", art: .farbe, beschreibung: "", standardwert: "#ffffff", minimumPx: nil),
        .init(name: "color-border", art: .farbe, beschreibung: "Pfeile in Abläufen und Linien der Hierarchie", standardwert: "#4a4a55", minimumPx: nil,
              erbtVon: "color-text-muted"),
        .init(name: "color-box-border", art: .farbe, beschreibung: "Kästen, Abläufe, Gruppen und Hierarchie", standardwert: "#4a4a55", minimumPx: nil,
              erbtVon: "color-border"),
        .init(name: "font-body", art: .schrift, beschreibung: "", standardwert: systemschrift, minimumPx: nil),
        .init(name: "font-heading", art: .schrift, beschreibung: "", standardwert: systemschrift, minimumPx: nil),
        .init(name: "font-code", art: .schrift, beschreibung: "", standardwert: "\"JetBrains Mono\", ui-monospace, Menlo, monospace", minimumPx: nil),
        .init(name: "font-weight-heading", art: .schriftstaerke, beschreibung: "", standardwert: "700", minimumPx: nil),
        .init(name: "letter-spacing-heading", art: .laufweite, beschreibung: "Negativ rückt die Buchstaben enger", standardwert: "0em", minimumPx: nil,
              bereich: -0.1...0.2, schritt: 0.01),
        .init(name: "line-height-heading", art: .zahl, beschreibung: "", standardwert: "1.15", minimumPx: nil,
              bereich: 0.9...1.6, schritt: 0.05),
        .init(name: "line-height-text", art: .zahl, beschreibung: "Als Vielfaches der Schriftgröße", standardwert: "1.4", minimumPx: nil,
              bereich: 1.2...2.0, schritt: 0.05),
        .init(name: "size-base", art: .groesse, beschreibung: "Fließtext (MD); alle Stufen bauen darauf auf", standardwert: "40px", minimumPx: 24,
              bereich: 24...72, schritt: 1),
        .init(name: "size-scale", art: .verhaeltnis, beschreibung: "Jede Stufe ist um diesen Faktor größer als die vorige", standardwert: "1.333", minimumPx: nil),
        .init(name: "size-code", art: .zahl, beschreibung: "Im Verhältnis zum Text, nie unter 24 px", standardwert: "1", minimumPx: nil,
              bereich: 0.6...1.0, schritt: 0.05),
        .init(name: "space-slide", art: .abstand, beschreibung: "An allen vier Seiten", standardwert: "96px", minimumPx: 0,
              bereich: 0...240, schritt: 4),
        .init(name: "space-block", art: .abstand, beschreibung: "Zwischen Absätzen, Listen, Code und Tabellen", standardwert: "32px", minimumPx: 0,
              bereich: 0...120, schritt: 4),
        .init(name: "space-gap", art: .abstand, beschreibung: "Zwischen Spalten und den Kästen von Abläufen und Gruppen", standardwert: "48px", minimumPx: 0,
              bereich: 0...160, schritt: 4),
        .init(name: "space-box-y", art: .abstand, beschreibung: "In Kästen von Abläufen, Gruppen, Hierarchien, Matrizen und Boxen", standardwert: "16px", minimumPx: 0,
              bereich: 0...80, schritt: 2),
        .init(name: "space-box-x", art: .abstand, beschreibung: "In Kästen von Abläufen, Gruppen, Hierarchien, Matrizen und Boxen", standardwert: "32px", minimumPx: 0,
              bereich: 0...120, schritt: 2),
        .init(name: "radius", art: .radius, beschreibung: "Kästen, Callouts und Code-Blöcke", standardwert: "12px", minimumPx: 0,
              bereich: 0...64, schritt: 2),
        .init(name: "radius-small", art: .radius, beschreibung: "Inline-Code und <mark>", standardwert: "6px", minimumPx: 0,
              bereich: 0...32, schritt: 1),
        .init(name: "border-width", art: .linie, beschreibung: "Kästen und Callouts; bei 0 grenzt nur die Fläche ab", standardwert: "3px", minimumPx: nil,
              bereich: 0...10, schritt: 1),
        .init(name: "line-width", art: .linie, beschreibung: "Mindestens 1 px, die Linien zeigen die Struktur", standardwert: "3px", minimumPx: nil,
              bereich: 1...10, erbtVon: "border-width", schritt: 1),
        .init(name: "shadow-offset", art: .abstand, beschreibung: "Harter Schatten in der Rahmenfarbe unter Kästen, Abläufen, Gruppen und Callouts mit Rahmen; bei 0 ohne", standardwert: "0px", minimumPx: 0,
              bereich: 0...16, schritt: 1),
        .init(name: "color-code-background", art: .farbe, beschreibung: "", standardwert: "#f2f4f7", minimumPx: nil,
              erbtVon: "color-surface"),
        .init(name: "color-code-text", art: .farbe, beschreibung: "", standardwert: "#1b1b1f", minimumPx: nil,
              erbtVon: "color-text"),
        .init(name: "color-code-border", art: .farbe, beschreibung: "", standardwert: "#4a4a55", minimumPx: nil,
              erbtVon: "color-box-border"),
        .init(name: "code-border-width", art: .linie, beschreibung: "Bei 0 ohne Rahmen", standardwert: "0px", minimumPx: nil,
              bereich: 0...10, schritt: 1),
        .init(name: "syntax-keyword", art: .farbe, beschreibung: "z. B. let, func, return", standardwert: "#7b2bb0", minimumPx: nil),
        .init(name: "syntax-string", art: .farbe, beschreibung: "Text in Anführungszeichen", standardwert: "#1e6b30", minimumPx: nil),
        .init(name: "syntax-number", art: .farbe, beschreibung: "z. B. 42, true, nil", standardwert: "#8a4b00", minimumPx: nil),
        .init(name: "syntax-function", art: .farbe, beschreibung: "", standardwert: "#0b55a8", minimumPx: nil),
        .init(name: "syntax-comment", art: .farbe, beschreibung: "Zusätzlich kursiv", standardwert: "#5b6270", minimumPx: nil),
        .init(name: "callout-style", art: .calloutstil, beschreibung: "", standardwert: CalloutStil.streifen.wert, minimumPx: nil),
        .init(name: "color-info", art: .farbe, beschreibung: "", standardwert: "#1f6feb", minimumPx: nil),
        .init(name: "color-info-surface", art: .farbe, beschreibung: "", standardwert: "#f2f4f7", minimumPx: nil,
              erbtVon: "color-surface"),
        .init(name: "color-success", art: .farbe, beschreibung: "", standardwert: "#1a7f37", minimumPx: nil),
        .init(name: "color-success-surface", art: .farbe, beschreibung: "", standardwert: "#f2f4f7", minimumPx: nil,
              erbtVon: "color-surface"),
        .init(name: "color-warning", art: .farbe, beschreibung: "", standardwert: "#9a6700", minimumPx: nil),
        .init(name: "color-warning-surface", art: .farbe, beschreibung: "", standardwert: "#f2f4f7", minimumPx: nil,
              erbtVon: "color-surface"),
        .init(name: "color-error", art: .farbe, beschreibung: "", standardwert: "#cf222e", minimumPx: nil),
        .init(name: "color-error-surface", art: .farbe, beschreibung: "", standardwert: "#f2f4f7", minimumPx: nil,
              erbtVon: "color-surface"),
        // Diagrams (ADR 0045): without their own value they look as before.
        .init(name: "color-chart-grid", art: .farbe, beschreibung: "Linien hinter den Werten und zwischen den Zeilen von Tabellen; die Form im Diagramm wählst du bei Vorlagen im Bereich Diagramme",
              standardwert: "#4a4a55", minimumPx: nil, erbtVon: "color-box-border"),
        .init(name: "color-chart-border", art: .farbe, beschreibung: "Balken, Segmente, Legende, Nulllinie und der Rahmen von Tabellen",
              standardwert: "#4a4a55", minimumPx: nil, erbtVon: "color-box-border"),
        .init(name: "color-chart-1", art: .farbe, beschreibung: "Reihenfolge der Farben in jedem Diagramm, beim Donut je Teil",
              standardwert: "#0b5cad", minimumPx: nil, erbtVon: "color-accent"),
        .init(name: "color-chart-2", art: .farbe, beschreibung: "", standardwert: "#1b1b1f", minimumPx: nil, erbtVon: "color-text"),
        .init(name: "color-chart-3", art: .farbe, beschreibung: "", standardwert: "#1f6feb", minimumPx: nil, erbtVon: "color-info"),
        .init(name: "color-chart-4", art: .farbe, beschreibung: "", standardwert: "#1a7f37", minimumPx: nil, erbtVon: "color-success"),
        .init(name: "color-chart-5", art: .farbe, beschreibung: "", standardwert: "#9a6700", minimumPx: nil, erbtVon: "color-warning"),
        .init(name: "color-chart-6", art: .farbe, beschreibung: "", standardwert: "#cf222e", minimumPx: nil, erbtVon: "color-error"),
        .init(name: "table-lines-weight", art: .auswahl, beschreibung: "", standardwert: TabellenLinienstaerke.kopf.wert, minimumPx: nil),
    ]

    public static let kontrastpaare: [Kontrastpaar] = [
        .init(vordergrund: "color-text", hintergrund: "color-background", minimum: 4.5),
        .init(vordergrund: "color-text-muted", hintergrund: "color-background", minimum: 4.5),
        .init(vordergrund: "color-link", hintergrund: "color-background", minimum: 4.5),
        .init(vordergrund: "color-text", hintergrund: "color-surface", minimum: 4.5),
        .init(vordergrund: "color-link", hintergrund: "color-surface", minimum: 4.5),
        // Headings are always large type on the slide (WCAG 1.4.3: 3 : 1).
        .init(vordergrund: "color-heading", hintergrund: "color-background", minimum: 3),
        .init(vordergrund: "color-on-accent", hintergrund: "color-accent", minimum: 4.5),
        // Borders, arrows and lines carry meaning: 3 : 1 against the background (WCAG 1.4.11).
        .init(vordergrund: "color-border", hintergrund: "color-background", minimum: 3),
        // Code blocks sit on their own background.
        .init(vordergrund: "color-code-text", hintergrund: "color-code-background", minimum: 4.5),
        .init(vordergrund: "syntax-keyword", hintergrund: "color-code-background", minimum: 4.5),
        .init(vordergrund: "syntax-string", hintergrund: "color-code-background", minimum: 4.5),
        .init(vordergrund: "syntax-number", hintergrund: "color-code-background", minimum: 4.5),
        .init(vordergrund: "syntax-function", hintergrund: "color-code-background", minimum: 4.5),
        .init(vordergrund: "syntax-comment", hintergrund: "color-code-background", minimum: 4.5),
    ] + ["info", "success", "warning", "error"].flatMap { v in
        // Tinted callouts: text, links and headings as usual, stripe 3 : 1 against the surface.
        [Kontrastpaar(vordergrund: "color-text", hintergrund: "color-\(v)-surface", minimum: 4.5),
         Kontrastpaar(vordergrund: "color-link", hintergrund: "color-\(v)-surface", minimum: 4.5),
         Kontrastpaar(vordergrund: "color-heading", hintergrund: "color-\(v)-surface", minimum: 3),
         Kontrastpaar(vordergrund: "color-\(v)", hintergrund: "color-\(v)-surface", minimum: 3)]
    }

    public static func token(_ name: String) -> TokenDefinition? {
        tokens.first { $0.name == name }
    }
}

/// The appearance of a deck: values for the token schema.
/// Missing or invalid values are replaced by the default value.
public struct Theme: Equatable, Hashable, Sendable, Codable {
    /// Fixed identifier in the Theme library; stays the same on rename.
    public var kennung: String
    /// Increases on every save to the library; basis for „Theme-Update verfügbar“.
    public var version: Int
    public var name: String
    /// Schema version with which the Theme was last saved.
    public var schemaVersion: Int
    /// Values by Token name (without leading `--`).
    public var werte: [String: String]
    /// Chosen Gestaltungsoptionen by name (ADR 0009); missing ones apply with their default value.
    public var gestaltungswerte: [String: String]
    /// The Vorlagen's own backgrounds by Gestaltungsoption, e.g. `title-background` (ADR 0012).
    /// Apply only if the option „Eigene Farbe“ or „Verlauf“ is chosen.
    public var hintergruende: [String: Hintergrund] = [:]
    /// Background images per area (Gestaltungsoption, e.g. `title-background`) as JPEG (ADR 0028). Not in the JSON:
    /// they live in the library next to `themes.json` and in the deck package under `theme-bilder/`.
    public var bilder: [String: Data] = [:]

    public init(name: String, werte: [String: String] = [:], gestaltung: [String: String] = [:],
                kennung: String = UUID().uuidString, version: Int = 1, schemaVersion: Int = TokenSchema.version) {
        self.name = name
        self.werte = werte
        self.gestaltungswerte = gestaltung
        self.kennung = kennung
        self.version = version
        self.schemaVersion = schemaVersion
    }

    /// Theme that is a fixed part of the app; not editable, not deletable.
    /// Only „Standard“ has tinted callout surfaces; other Themes take over the surface without their own value.
    public static let standard = Theme(name: "Standard", werte: [
        "color-info-surface": "#e8f0fe", "color-success-surface": "#e6f4ea",
        "color-warning-surface": "#fff4d6", "color-error-surface": "#fdecea",
    ], kennung: ThemeBibliothek.standardKennung)

    /// Renamed Tokens: old name → new name. Adopted on load, provided the new one is missing.
    static let umbenannt = ["space": "space-slide"]

    private enum Schluessel: String, CodingKey { case kennung, version, name, schemaVersion, werte, gestaltung, hintergruende }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Schluessel.self)
        try c.encode(kennung, forKey: .kennung)
        try c.encode(version, forKey: .version)
        try c.encode(name, forKey: .name)
        try c.encode(schemaVersion, forKey: .schemaVersion)
        try c.encode(werte, forKey: .werte)
        if !gestaltungswerte.isEmpty { try c.encode(gestaltungswerte, forKey: .gestaltung) }
        if !hintergruende.isEmpty { try c.encode(hintergruende, forKey: .hintergruende) }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Schluessel.self)
        name = try c.decode(String.self, forKey: .name)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? TokenSchema.version
        var gelesen = try c.decodeIfPresent([String: String].self, forKey: .werte) ?? [:]
        TypoSkala.rechneEinzelgroessenUm(&gelesen)
        for (alt, neu) in Self.umbenannt {
            if let wert = gelesen.removeValue(forKey: alt), gelesen[neu] == nil { gelesen[neu] = wert }
        }
        werte = gelesen
        var gestaltung = try c.decodeIfPresent([String: String].self, forKey: .gestaltung) ?? [:]
        // Former option „section-kicker“ (color or code font in one) split into color and font.
        if let alt = gestaltung.removeValue(forKey: "section-kicker") {
            if alt == "accent", gestaltung["section-kicker-color"] == nil { gestaltung["section-kicker-color"] = "accent" }
            if alt == "code", gestaltung["section-kicker-font"] == nil { gestaltung["section-kicker-font"] = "code" }
        }
        // The divider line between columns no longer exists (ADR 0021).
        gestaltung["split-divider"] = nil
        // „Text auf Hintergrundbild“ (box or veil) is replaced: dimming the image is the default (ADR 0029).
        for praefix in ["title", "section", "statement"] { gestaltung["\(praefix)-image-text"] = nil }
        // Title sizes as size steps (ADR 0018).
        for name in ["title-size", "content-title-size", "section-size", "statement-size"] {
            if let alt = gestaltung[name], let stufe = ["m": "2xl", "l": "3xl", "xl": "4xl"][alt] { gestaltung[name] = stufe }
        }
        gestaltungswerte = gestaltung
        hintergruende = try c.decodeIfPresent([String: Hintergrund].self, forKey: .hintergruende) ?? [:]
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        if let k = try c.decodeIfPresent(String.self, forKey: .kennung) {
            kennung = k
        } else if name == "Standard" && werte.isEmpty {
            kennung = ThemeBibliothek.standardKennung
        } else {
            // Theme from before the library: stable identifier from the name.
            kennung = "import-" + Deck.vereinheitlicht(name)
        }
    }

    /// The effective value of a Token: its own if valid, otherwise the default value.
    public func wert(_ token: String) -> String {
        guard let definition = TokenSchema.token(token) else { return werte[token] ?? "" }
        if let eigener = werte[token], definition.pruefe(eigener) == nil {
            return eigener.trimmingCharacters(in: .whitespaces)
        }
        if let erbt = definition.erbtVon { return definition.angepasst(wert(erbt)) }
        return definition.standardwert
    }

    /// All Tokens as CSS variables, in schema order, plus the size steps of the type scale (ADR 0018).
    public var css: String {
        var zeilen = TokenSchema.tokens.map { "  --\($0.name): \(wert($0.name));" }
        zeilen += Groessenstufe.allCases.map { "  \($0.token): \(TypoSkala.px(groesse($0)));" }
        return ":root {\n" + zeilen.joined(separator: "\n") + "\n}"
    }

    /// Dark Theme: light text on a dark background – background closer to black than to white.
    public var istDunkel: Bool {
        guard let grund = Farbe(css: wert("color-background")) else { return false }
        return grund.kontrast(zu: Farbe(rot: 0, gruen: 0, blau: 0)) < grund.kontrast(zu: Farbe(rot: 255, gruen: 255, blau: 255))
    }

    /// Below this margin (in pixels) the content sits so close to the edge that projectors can crop it.
    public static let mindestrand = 32.0

    /// The slide margin is narrower than the minimum margin: the editor points this out, it is not a block.
    public var folienrandZuSchmal: Bool { (Double(wert("space-slide").dropLast(2)) ?? 96) < Self.mindestrand }

    /// Size of code in running text: `size-code` times the text size, never below 24 px (as in the slide's stylesheet).
    public var codegroesse: (px: Double, amMinimum: Bool) {
        let gewuenscht = groesse(.md) * (Double(wert("size-code")) ?? 1)
        return (max(TypoSkala.mindestgroesse, gewuenscht), gewuenscht < TypoSkala.mindestgroesse)
    }

    /// Size of a step in slide pixels: base size × ratio^exponent, never below 24 px.
    public func groesse(_ stufe: Groessenstufe) -> Double {
        let basis = Double(wert("size-base").dropLast(2)) ?? 40
        let faktor = TypoSkala.verhaeltnisse.first { $0.wert == wert("size-scale") }?.faktor ?? 4.0 / 3.0
        return max(TypoSkala.mindestgroesse, basis * pow(faktor, Double(stufe.exponent)))
    }
}

/// Step of the type scale in T-shirt size (ADR 0018). In slides as class `size-…`, the Token behind it is internal (ADR 0019).
/// A step belongs to no HTML element; which step text and headings get is determined by the scaffold.
public enum Groessenstufe: String, CaseIterable, Sendable {
    case sm, md, lg, xl, xxl = "2xl", xxxl = "3xl", xxxxl = "4xl"

    /// Power of the ratio: `md` is the base size.
    var exponent: Int { Self.allCases.firstIndex(of: self)! - 1 }

    public var token: String { "--size-\(rawValue)" }
    public var klasse: String { "size-\(rawValue)" }
    /// Short name in the UI, e.g. „2XL“.
    public var anzeige: String { rawValue.uppercased() }

    /// Step shifted by `schritte`, limited to the scale and never below `untergrenze`.
    func verschoben(um schritte: Int, untergrenze: Groessenstufe = .sm) -> Groessenstufe {
        let alle = Self.allCases
        let index = min(max(alle.firstIndex(of: self)! + schritte, alle.firstIndex(of: untergrenze)!), alle.count - 1)
        return alle[index]
    }

    /// Former size Tokens in slides (ADR 0010) → steps.
    static let fruehereTokens = ["--size-text": "--size-md", "--size-h3": "--size-lg", "--size-h2": "--size-xl", "--size-h1": "--size-2xl"]
}

/// Type scale (ADR 0010): font sizes from base size and ratio.
public enum TypoSkala {
    public struct Verhaeltnis: Equatable, Sendable {
        public let wert: String
        public let name: String
        public let faktor: Double

    }

    /// No step lies below it: text on slides stays legible from a distance.
    public static let mindestgroesse = 24.0

    /// Named by effect, not by musical intervals (ADR 0018).
    public static var verhaeltnisse: [Verhaeltnis] {
        [
            .init(wert: "1.2", name: Lokalisierung.anzeige("Dezent"), faktor: 1.2),
            .init(wert: "1.25", name: Lokalisierung.anzeige("Ausgewogen"), faktor: 1.25),
            .init(wert: "1.333", name: Lokalisierung.anzeige("Deutlich"), faktor: 4.0 / 3.0),
            .init(wert: "1.5", name: Lokalisierung.anzeige("Kräftig"), faktor: 1.5),
        ]
    }

    /// Pixel value with at most one decimal place, without „.0“.
    public static func px(_ wert: Double) -> String {
        let gerundet = (wert * 10).rounded() / 10
        return gerundet == gerundet.rounded() ? "\(Int(gerundet))px" : "\(gerundet)px"
    }

    /// The ratio closest to (Folientitel / text)^(1/3).
    static func naechstesVerhaeltnis(text: Double, h1: Double) -> String {
        let ziel = pow(h1 / text, 1.0 / 3.0)
        return verhaeltnisse.min { abs($0.faktor - ziel) < abs($1.faktor - ziel) }!.wert
    }

    /// Converts Themes with the former individual sizes (`size-text`, `size-h1` …) into base size and ratio.
    static func rechneEinzelgroessenUm(_ werte: inout [String: String]) {
        let alt = ["size-text", "size-h1", "size-h2", "size-h3"]
        guard alt.contains(where: { werte[$0] != nil }) else { return }
        func px(_ name: String, _ standard: Double) -> Double {
            werte[name].flatMap { w in w.hasSuffix("px") ? Double(w.dropLast(2).trimmingCharacters(in: .whitespaces)) : nil } ?? standard
        }
        let text = px("size-text", 40), h1 = px("size-h1", 88)
        if werte["size-text"] != nil, werte["size-base"] == nil { werte["size-base"] = Self.px(text) }
        if werte["size-scale"] == nil { werte["size-scale"] = naechstesVerhaeltnis(text: text, h1: h1) }
        for name in alt { werte[name] = nil }
    }
}
