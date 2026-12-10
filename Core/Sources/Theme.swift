import Foundation

/// Ein Token des Token-Schemas: benannter Designwert mit Standardwert und Prüfregel.
public struct TokenDefinition: Equatable, Sendable {
    public enum Art: String, Sendable {
        case farbe, schrift, groesse, abstand, radius, verhaeltnis
        /// Schriftstärke 100–900 in Hunderterschritten.
        case schriftstaerke
        /// Laufweite in `em`, z. B. `-0.02em`.
        case laufweite
        /// Zahl ohne Einheit im erlaubten `bereich`, z. B. Zeilenhöhe oder Faktor.
        case zahl
        /// Strichstärke in px im erlaubten `bereich`.
        case linie
        /// Stil der Callouts: nur die Werte von `CalloutStil`.
        case calloutstil
        /// Eine von wenigen Möglichkeiten, die `TokenSchema.auswahl` für den Token nennt (Tabellen).
        case auswahl
    }

    public let name: String
    public let art: Art
    public let beschreibung: String
    /// Beschreibung in der App-Sprache.
    public var beschreibungText: String { Lokalisierung.anzeige(beschreibung) }
    /// Titel in der App-Sprache – so nennt die Oberfläche den Token, nie mit seinem Namen (ADR 0019).
    public var titelText: String { Lokalisierung.anzeige(TokenSchema.titel[name] ?? name) }
    public let standardwert: String
    /// Untergrenze in px für Größen und Abstände.
    public let minimumPx: Double?
    /// Erlaubter Bereich für Zahl, Laufweite (in em) und Linie (in px).
    public var bereich: ClosedRange<Double>? = nil
    /// Ohne eigenen Wert gilt der Wert dieses Tokens – so bleibt das Aussehen bestehender Themes gleich.
    public var erbtVon: String? = nil
    /// Schritt des Steppers im Theme-Editor; zusammen mit `bereich`.
    public var schritt: Double? = nil

    /// Titel im Theme-Editor: in der Gruppe kürzer, z. B. „Text“ statt „Textschrift“. Meldungen außerhalb
    /// der Gruppe (Kontrast) nennen den eindeutigen `titelText`.
    public var editorTitel: String {
        TokenSchema.kurztitel[name].map(Lokalisierung.anzeige) ?? titelText
    }

    /// Zahl mit Stepper: Bereich und Schritt sind festgelegt.
    public var mitStepper: Bool { bereich != nil && schritt != nil }

    /// Einheit hinter der Zahl: px, em oder keine.
    public var einheit: String {
        if inPixeln { return "px" }
        return art == .laufweite ? "em" : ""
    }

    /// Wert aus einer Zahl, auf die Genauigkeit des Schritts gerundet und mit Einheit, z. B. 1.45 oder „-0.02em“.
    public func formatiert(_ zahl: Double) -> String {
        let stellen = max(0, Int((-log10(schritt ?? 1)).rounded(.up)))
        let faktor = pow(10, Double(stellen))
        let gerundet = (zahl * faktor).rounded() / faktor
        return Self.text(gerundet == 0 ? 0 : gerundet) + einheit
    }

    /// Die Zahl eines Werts ohne Einheit.
    public func zahl(aus wert: String) -> Double? {
        var w = wert.trimmingCharacters(in: .whitespaces)
        if !einheit.isEmpty, w.hasSuffix(einheit) { w = String(w.dropLast(einheit.count)) }
        return Double(w)
    }

    /// Wert aus einer Eingabe im Zahlenfeld: Ziffern, ein Dezimaltrenner (Komma wird Punkt) und ein Minus, wo der
    /// Bereich negative Werte erlaubt; dazu die Einheit. Ohne Ziffer leer.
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

    /// Gruppe im Theme-Editor (Linien, Ecken und Callouts stehen bei den Kästen, Tabellenlinien bei den Diagrammen, Code-Farben bei Code).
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

    /// Wert in px: Der Theme-Editor zeigt nur die Zahl, „px“ steht fest dahinter.
    public var inPixeln: Bool { [.groesse, .abstand, .radius, .linie].contains(art) }

    /// Die Zahl eines Pixelwerts ohne Einheit, z. B. „12“ aus „12px“.
    public static func pixelzahl(_ wert: String) -> String {
        let w = wert.trimmingCharacters(in: .whitespaces)
        return w.hasSuffix("px") ? String(w.dropLast(2)) : w
    }

    /// Pixelwert aus einer Eingabe im Zahlenfeld: nur Ziffern und ein Dezimaltrenner (Komma wird zum Punkt);
    /// ohne Ziffer leer.
    public static func pixelwert(ausEingabe eingabe: String) -> String {
        let zahl = zahlText(ausEingabe: eingabe, negativ: false)
        return zahl.isEmpty ? "" : zahl + "px"
    }

    /// Wert aus einem anderen Token (`erbtVon`), in den eigenen Bereich geholt – z. B. die Linienstärke
    /// bei Rahmen 0 px auf 1 px.
    func angepasst(_ geerbt: String) -> String {
        guard pruefe(geerbt) != nil else { return geerbt }
        if art == .linie, let bereich, let px = Double(Self.pixelzahl(geerbt)) {
            return Self.text(min(max(px, bereich.lowerBound), bereich.upperBound)) + "px"
        }
        return standardwert
    }

    /// `nil`, wenn der Wert gültig ist, sonst eine Meldung.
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

    /// Zahl ohne überflüssige Nachkommastellen, z. B. „1“ statt „1.0“.
    static func text(_ zahl: Double?) -> String {
        guard let zahl else { return "" }
        return zahl == zahl.rounded() ? String(Int(zahl)) : String(zahl)
    }
}

/// Stil der Callouts (ADR 0025): Streifen links oder Rahmen rundum in der Variantenfarbe, oder ohne beides (nur getönte Fläche).
/// Der Rahmen hat die Rahmenstärke der Kästen: ohne Rahmen bei Themes, deren Kästen keinen haben.
public enum CalloutStil: String, CaseIterable, Sendable {
    case streifen = "stripe", rahmen = "border", ohne = "none"

    public var wert: String { rawValue }

    /// Name in der App-Sprache.
    public var name: String { let text = switch self {
        case .streifen: "Streifen"
        case .rahmen: "Rahmen"
        case .ohne: "Ohne"
        }
        return Lokalisierung.anzeige(text) }
}

/// Stärke der Linien einer Tabelle: Kopfzeile und Zeilenkopf dick, alles andere dünn – oder alle Linien dick.
public enum TabellenLinienstaerke: String, CaseIterable, Sendable {
    case kopf = "header", alle = "all"

    public var wert: String { rawValue }

    /// Name in der App-Sprache.
    public var name: String { Lokalisierung.anzeige(self == .kopf ? "Nur Kopf dick" : "Alle dick") }
}

/// Ein Paar aus Vordergrund- und Hintergrund-Token, das einen Mindestkontrast einhalten muss (Regel „Kontrast im Theme“).
public struct Kontrastpaar: Equatable, Sendable {
    public let vordergrund: String
    public let hintergrund: String
    public let minimum: Double
    /// Gestaltungsoption, die das Paar verursacht, z. B. „Section: Dachzeile“; `nil` bei Paaren des Token-Schemas.
    public var grund: String? = nil

    /// Der Grund in der App-Sprache: Bereich und Option einzeln übersetzt.
    public var grundText: String? {
        grund.map { $0.components(separatedBy: ": ").map(Lokalisierung.anzeige).joined(separator: ": ") }
    }
}

/// Die von der App fest vorgegebenen Tokens. Ein neuer Token ist ein neuer Eintrag hier –
/// Theme-Editor, Kontrastprüfung, Regel „Farben aus dem Theme“, Agent-Werkzeuge und Export lesen alle aus dieser Tabelle.
public enum TokenSchema {
    /// Die erlaubten Werte der Tokens der Art `.auswahl`, mit Namen für den Theme-Editor.
    public static var auswahl: [String: [(wert: String, name: String)]] {
        ["table-lines-weight": TabellenLinienstaerke.allCases.map { ($0.wert, $0.name) }]
    }

    /// Titel je Token für die Oberfläche (deutscher Ausgangstext). Tokens sind intern (ADR 0019).
    /// Titel eines Tokens in der App-Sprache.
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

    /// Kürzere Titel im Theme-Editor, wo die Gruppe den Rest sagt (deutscher Ausgangstext).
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

    /// Standard für neue Themes: die mitgelieferten Schriften (ADR 0078), mit Systemschrift als Rückfall.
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
        // Diagramme (ADR 0045): ohne eigenen Wert sehen sie aus wie vorher.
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
        // Überschriften sind auf der Folie immer große Schrift (WCAG 1.4.3: 3 : 1).
        .init(vordergrund: "color-heading", hintergrund: "color-background", minimum: 3),
        .init(vordergrund: "color-on-accent", hintergrund: "color-accent", minimum: 4.5),
        // Rahmen, Pfeile und Linien tragen Bedeutung: 3 : 1 gegen den Hintergrund (WCAG 1.4.11).
        .init(vordergrund: "color-border", hintergrund: "color-background", minimum: 3),
        // Code-Blöcke stehen auf eigenem Hintergrund.
        .init(vordergrund: "color-code-text", hintergrund: "color-code-background", minimum: 4.5),
        .init(vordergrund: "syntax-keyword", hintergrund: "color-code-background", minimum: 4.5),
        .init(vordergrund: "syntax-string", hintergrund: "color-code-background", minimum: 4.5),
        .init(vordergrund: "syntax-number", hintergrund: "color-code-background", minimum: 4.5),
        .init(vordergrund: "syntax-function", hintergrund: "color-code-background", minimum: 4.5),
        .init(vordergrund: "syntax-comment", hintergrund: "color-code-background", minimum: 4.5),
    ] + ["info", "success", "warning", "error"].flatMap { v in
        // Getönte Callouts: Text, Links und Überschriften wie sonst, Streifen 3 : 1 gegen die Fläche.
        [Kontrastpaar(vordergrund: "color-text", hintergrund: "color-\(v)-surface", minimum: 4.5),
         Kontrastpaar(vordergrund: "color-link", hintergrund: "color-\(v)-surface", minimum: 4.5),
         Kontrastpaar(vordergrund: "color-heading", hintergrund: "color-\(v)-surface", minimum: 3),
         Kontrastpaar(vordergrund: "color-\(v)", hintergrund: "color-\(v)-surface", minimum: 3)]
    }

    public static func token(_ name: String) -> TokenDefinition? {
        tokens.first { $0.name == name }
    }
}

/// Das Erscheinungsbild eines Decks: Werte für das Token-Schema.
/// Fehlende oder ungültige Werte werden durch den Standardwert ersetzt.
public struct Theme: Equatable, Hashable, Sendable, Codable {
    /// Feste Kennung in der Theme-Bibliothek; bleibt bei Umbenennung gleich.
    public var kennung: String
    /// Steigt bei jedem Speichern in der Bibliothek; Grundlage für „Theme-Update verfügbar“.
    public var version: Int
    public var name: String
    /// Schema-Version, mit der das Theme zuletzt gespeichert wurde.
    public var schemaVersion: Int
    /// Werte nach Token-Name (ohne führendes `--`).
    public var werte: [String: String]
    /// Gewählte Gestaltungsoptionen nach Name (ADR 0009); fehlende gelten mit ihrem Standardwert.
    public var gestaltungswerte: [String: String]
    /// Eigene Hintergründe der Vorlagen nach Gestaltungsoption, z. B. `title-background` (ADR 0012).
    /// Gelten nur, wenn die Option „Eigene Farbe“ oder „Verlauf“ gewählt ist.
    public var hintergruende: [String: Hintergrund] = [:]
    /// Hintergrundbilder je Bereich (Gestaltungsoption, z. B. `title-background`) als JPEG (ADR 0028). Nicht im JSON:
    /// Sie liegen in der Bibliothek neben `themes.json` und im Deck-Paket unter `theme-bilder/`.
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

    /// Fest zur App gehörendes Theme; nicht änderbar, nicht löschbar.
    /// Getönte Callout-Flächen hat nur „Standard“; andere Themes übernehmen ohne eigenen Wert die Fläche.
    public static let standard = Theme(name: "Standard", werte: [
        "color-info-surface": "#e8f0fe", "color-success-surface": "#e6f4ea",
        "color-warning-surface": "#fff4d6", "color-error-surface": "#fdecea",
    ], kennung: ThemeBibliothek.standardKennung)

    /// Umbenannte Tokens: alter Name → neuer Name. Beim Laden übernommen, sofern der neue fehlt.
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
        // Frühere Option „section-kicker“ (Farbe oder Code-Schrift in einem) in Farbe und Schrift aufteilen.
        if let alt = gestaltung.removeValue(forKey: "section-kicker") {
            if alt == "accent", gestaltung["section-kicker-color"] == nil { gestaltung["section-kicker-color"] = "accent" }
            if alt == "code", gestaltung["section-kicker-font"] == nil { gestaltung["section-kicker-font"] = "code" }
        }
        // Die Trennlinie zwischen Spalten gibt es nicht mehr (ADR 0021).
        gestaltung["split-divider"] = nil
        // „Text auf Hintergrundbild“ (Kasten oder Schleier) ist ersetzt: Bild abschwächen ist der Standard (ADR 0029).
        for praefix in ["title", "section", "statement"] { gestaltung["\(praefix)-image-text"] = nil }
        // Titelgrößen als Größenstufen (ADR 0018).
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
            // Theme aus einer Zeit vor der Bibliothek: stabile Kennung aus dem Namen.
            kennung = "import-" + Deck.vereinheitlicht(name)
        }
    }

    /// Der wirksame Wert eines Tokens: der eigene, sofern gültig, sonst der Standardwert.
    public func wert(_ token: String) -> String {
        guard let definition = TokenSchema.token(token) else { return werte[token] ?? "" }
        if let eigener = werte[token], definition.pruefe(eigener) == nil {
            return eigener.trimmingCharacters(in: .whitespaces)
        }
        if let erbt = definition.erbtVon { return definition.angepasst(wert(erbt)) }
        return definition.standardwert
    }

    /// Alle Tokens als CSS-Variablen, in Schema-Reihenfolge, dazu die Größenstufen der Typo-Skala (ADR 0018).
    public var css: String {
        var zeilen = TokenSchema.tokens.map { "  --\($0.name): \(wert($0.name));" }
        zeilen += Groessenstufe.allCases.map { "  \($0.token): \(TypoSkala.px(groesse($0)));" }
        return ":root {\n" + zeilen.joined(separator: "\n") + "\n}"
    }

    /// Dunkles Theme: heller Text auf dunklem Hintergrund – Hintergrund näher an Schwarz als an Weiß.
    public var istDunkel: Bool {
        guard let grund = Farbe(css: wert("color-background")) else { return false }
        return grund.kontrast(zu: Farbe(rot: 0, gruen: 0, blau: 0)) < grund.kontrast(zu: Farbe(rot: 255, gruen: 255, blau: 255))
    }

    /// Unter diesem Rand (in Pixeln) steht der Inhalt so nah an der Kante, dass Beamer ihn abschneiden können.
    public static let mindestrand = 32.0

    /// Der Folienrand ist schmaler als der Mindestrand: Der Editor weist darauf hin, es ist keine Sperre.
    public var folienrandZuSchmal: Bool { (Double(wert("space-slide").dropLast(2)) ?? 96) < Self.mindestrand }

    /// Größe von Code im Fließtext: `size-code` mal die Textgröße, nie unter 24 px (wie im Stylesheet der Folie).
    public var codegroesse: (px: Double, amMinimum: Bool) {
        let gewuenscht = groesse(.md) * (Double(wert("size-code")) ?? 1)
        return (max(TypoSkala.mindestgroesse, gewuenscht), gewuenscht < TypoSkala.mindestgroesse)
    }

    /// Größe einer Stufe in Folienpixeln: Grundgröße × Verhältnis^Exponent, nie unter 24 px.
    public func groesse(_ stufe: Groessenstufe) -> Double {
        let basis = Double(wert("size-base").dropLast(2)) ?? 40
        let faktor = TypoSkala.verhaeltnisse.first { $0.wert == wert("size-scale") }?.faktor ?? 4.0 / 3.0
        return max(TypoSkala.mindestgroesse, basis * pow(faktor, Double(stufe.exponent)))
    }
}

/// Stufe der Typo-Skala in T-Shirt-Größe (ADR 0018). In Slides als Klasse `size-…`, das Token dahinter ist intern (ADR 0019).
/// Eine Stufe gehört zu keinem HTML-Element; welche Stufe Text und Überschriften bekommen, legt das Gerüst fest.
public enum Groessenstufe: String, CaseIterable, Sendable {
    case sm, md, lg, xl, xxl = "2xl", xxxl = "3xl", xxxxl = "4xl"

    /// Potenz des Verhältnisses: `md` ist die Grundgröße.
    var exponent: Int { Self.allCases.firstIndex(of: self)! - 1 }

    public var token: String { "--size-\(rawValue)" }
    public var klasse: String { "size-\(rawValue)" }
    /// Kurzname in der Oberfläche, z. B. „2XL“.
    public var anzeige: String { rawValue.uppercased() }

    /// Stufe um `schritte` verschoben, begrenzt auf die Skala und nie unter `untergrenze`.
    func verschoben(um schritte: Int, untergrenze: Groessenstufe = .sm) -> Groessenstufe {
        let alle = Self.allCases
        let index = min(max(alle.firstIndex(of: self)! + schritte, alle.firstIndex(of: untergrenze)!), alle.count - 1)
        return alle[index]
    }

    /// Frühere Größen-Tokens in Slides (ADR 0010) → Stufen.
    static let fruehereTokens = ["--size-text": "--size-md", "--size-h3": "--size-lg", "--size-h2": "--size-xl", "--size-h1": "--size-2xl"]
}

/// Typo-Skala (ADR 0010): Schriftgrößen aus Grundgröße und Verhältnis.
public enum TypoSkala {
    public struct Verhaeltnis: Equatable, Sendable {
        public let wert: String
        public let name: String
        public let faktor: Double

    }

    /// Keine Stufe liegt darunter: Text auf Folien bleibt aus Entfernung lesbar.
    public static let mindestgroesse = 24.0

    /// Nach der Wirkung benannt, nicht nach musikalischen Intervallen (ADR 0018).
    public static var verhaeltnisse: [Verhaeltnis] {
        [
            .init(wert: "1.2", name: Lokalisierung.anzeige("Dezent"), faktor: 1.2),
            .init(wert: "1.25", name: Lokalisierung.anzeige("Ausgewogen"), faktor: 1.25),
            .init(wert: "1.333", name: Lokalisierung.anzeige("Deutlich"), faktor: 4.0 / 3.0),
            .init(wert: "1.5", name: Lokalisierung.anzeige("Kräftig"), faktor: 1.5),
        ]
    }

    /// Pixelwert mit höchstens einer Nachkommastelle, ohne „.0“.
    public static func px(_ wert: Double) -> String {
        let gerundet = (wert * 10).rounded() / 10
        return gerundet == gerundet.rounded() ? "\(Int(gerundet))px" : "\(gerundet)px"
    }

    /// Das Verhältnis, das (Folientitel / Text)^(1/3) am nächsten kommt.
    static func naechstesVerhaeltnis(text: Double, h1: Double) -> String {
        let ziel = pow(h1 / text, 1.0 / 3.0)
        return verhaeltnisse.min { abs($0.faktor - ziel) < abs($1.faktor - ziel) }!.wert
    }

    /// Rechnet Themes mit den früheren Einzelgrößen (`size-text`, `size-h1` …) in Grundgröße und Verhältnis um.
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
