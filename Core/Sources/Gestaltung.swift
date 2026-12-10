import Foundation

/// A Gestaltungsoption: a selection from a few possibilities with which a Theme defines the appearance of a Vorlage
/// or a Baustein. Tokens only, no CSS of its own (ADR 0009).
public struct GestaltungsOption: Equatable, Sendable {
    public struct Wahl: Equatable, Sendable {
        public let wert: String
        public let name: String
        /// Name in the app language.
        public var titel: String { Lokalisierung.anzeige(name) }
    }

    /// Key in the Theme, e.g. `section-background`.
    public let name: String
    /// Group in the Theme editor, e.g. „Section“.
    public let bereich: String
    /// Label in the Theme editor, e.g. „Hintergrund“.
    public let beschriftung: String
    /// Caption in the app language.
    public var titel: String { Lokalisierung.anzeige(beschriftung) }
    public let auswahl: [Wahl]
    public let standardwert: String
    /// For free character input instead of a selection: at most this many characters (styling only, not read aloud).
    public var maxZeichen: Int? = nil
    /// Fixed (ADR 0047): free slides have no layout options in the Theme. The value is always the default value,
    /// stored values of older Themes are ignored, and the Theme editor does not show the option.
    public var festgelegt: Bool = false

    /// Setting for the background image of an area (weaken image, text color on image, ADR 0029): appears in the
    /// Theme editor next to the image, not as a row of its own.
    public var istBildEinstellung: Bool { name.hasSuffix("-image-soften") || name.hasSuffix("-image-color") }

    /// Validates a freely entered value; `nil` if it is unusable.
    func gueltigesZeichen(_ wert: String) -> String? {
        guard let maxZeichen else { return nil }
        let w = wert.trimmingCharacters(in: .whitespaces)
        // `{n}` is the placeholder for the number; other curly braces are not allowed.
        let ohnePlatzhalter = w.replacingOccurrences(of: "{n}", with: "")
        guard (1...maxZeichen).contains(w.count),
              !ohnePlatzhalter.contains(where: { "\"\\{}<>;'".contains($0) || $0.isNewline }) else { return nil }
        return w
    }
}

/// The Gestaltungsoptionen fixed by the app. A new option is a new entry here
/// together with its CSS and its contrast pairs in `Gestaltung`.
public enum GestaltungsSchema {
    private static func w(_ wert: String, _ name: String) -> GestaltungsOption.Wahl { .init(wert: wert, name: name) }

    private static let hintergrund = [w("color", "Farbe"), w("gradient", "Verlauf"), w("image", "Bild")]
    /// Color and gradient exist for every slide type, an image only for Titelfolie and Section.
    private static let hintergrundOhneBild = [w("color", "Farbe"), w("gradient", "Verlauf")]
    private static let waagrecht = [w("start", "Links"), w("center", "Mittig")]
    private static let senkrecht = [w("top", "Oben"), w("middle", "Mitte"), w("bottom", "Unten")]
    /// Title sizes as steps of the type scale (ADR 0018).
    private static let groesse = [Groessenstufe.xxl, .xxxl, .xxxxl].map { w($0.rawValue, $0.anzeige) }
    /// Content Vorlagen: image with veil over the whole slide (ADR 0015).
    private static let ohneBild = [w("none", "Ohne"), w("image", "Bild")]

    /// Weight of the title: „theme“ takes the weight of the headings from the Theme.
    private static let staerke = [w("theme", "Wie im Theme"), w("400", "Normal"), w("500", "Mittel"), w("600", "Halbfett"),
                                  w("700", "Fett"), w("800", "Extrafett")]

    public static let optionen: [GestaltungsOption] = [
        .init(name: "title-background", bereich: "Titelfolie", beschriftung: "Hintergrund", auswahl: hintergrund, standardwert: "color"),
        .init(name: "title-align", bereich: "Titelfolie", beschriftung: "Ausrichtung", auswahl: waagrecht, standardwert: "center"),
        .init(name: "title-valign", bereich: "Titelfolie", beschriftung: "Vertikale Lage", auswahl: senkrecht, standardwert: "middle"),
        .init(name: "title-size", bereich: "Titelfolie", beschriftung: "Titelgröße", auswahl: groesse, standardwert: "3xl"),
        .init(name: "title-weight", bereich: "Titelfolie", beschriftung: "Stärke des Titels", auswahl: staerke, standardwert: "theme"),

        // Free slides (Title + Content, Two Columns): fixed, no area in the Theme editor (ADR 0047).
        .init(name: "content-title-align", bereich: "Titel + Inhalt", beschriftung: "Ausrichtung des Titels", auswahl: waagrecht, standardwert: "start", festgelegt: true),
        .init(name: "content-title-size", bereich: "Titel + Inhalt", beschriftung: "Titelgröße", auswahl: groesse, standardwert: "2xl", festgelegt: true),
        .init(name: "content-background-image", bereich: "Titel + Inhalt", beschriftung: "Hintergrundbild", auswahl: ohneBild, standardwert: "none", festgelegt: true),
        .init(name: "nested-lists", bereich: "Titel + Inhalt", beschriftung: "Verschachtelte Listen",
              auswahl: [w("same", "Gleich groß"), w("smaller", "Kleiner je Ebene")], standardwert: "smaller", festgelegt: true),
        .init(name: "split-gap", bereich: "Zwei Spalten", beschriftung: "Abstand", auswahl: [w("narrow", "Eng"), w("normal", "Normal"), w("wide", "Weit")], standardwert: "normal", festgelegt: true),
        .init(name: "split-background-image", bereich: "Zwei Spalten", beschriftung: "Hintergrundbild", auswahl: ohneBild, standardwert: "none", festgelegt: true),
        // The subtitle of the Titelfolie is framed: its color is chosen by the Theme.
        .init(name: "subtitle-color", bereich: "Titelfolie", beschriftung: "Farbe des Untertitels",
              auswahl: [w("muted", "Nebentext"), w("text", "Text"), w("accent", "Akzent")], standardwert: "muted"),
        .init(name: "subtitle-font", bereich: "Titelfolie", beschriftung: "Schrift des Untertitels",
              auswahl: [w("text", "Textschrift"), w("heading", "Überschriftenschrift"), w("code", "Code-Schrift")], standardwert: "text"),

        .init(name: "section-background", bereich: "Section", beschriftung: "Hintergrund", auswahl: hintergrund, standardwert: "color"),
        .init(name: "section-align", bereich: "Section", beschriftung: "Ausrichtung", auswahl: waagrecht, standardwert: "start"),
        .init(name: "section-valign", bereich: "Section", beschriftung: "Vertikale Lage", auswahl: senkrecht, standardwert: "middle"),
        .init(name: "section-size", bereich: "Section", beschriftung: "Titelgröße", auswahl: groesse, standardwert: "3xl"),
        .init(name: "section-weight", bereich: "Section", beschriftung: "Stärke des Titels", auswahl: staerke, standardwert: "theme"),
        .init(name: "section-kicker-color", bereich: "Section", beschriftung: "Farbe der Dachzeile",
              auswahl: [w("text", "Text"), w("muted", "Nebentext"), w("accent", "Akzent")], standardwert: "text"),
        .init(name: "section-kicker-font", bereich: "Section", beschriftung: "Schrift der Dachzeile",
              auswahl: [w("text", "Textschrift"), w("code", "Code-Schrift")], standardwert: "text"),

        .init(name: "statement-background", bereich: "Statement", beschriftung: "Hintergrund", auswahl: hintergrundOhneBild, standardwert: "color"),
        .init(name: "statement-align", bereich: "Statement", beschriftung: "Ausrichtung", auswahl: waagrecht, standardwert: "center"),
        .init(name: "statement-size", bereich: "Statement", beschriftung: "Titelgröße", auswahl: groesse, standardwert: "3xl"),

        .init(name: "agenda-direction", bereich: "Agenda", beschriftung: "Richtung",
              auswahl: [w("vertical", "Senkrecht"), w("horizontal", "Waagerecht")], standardwert: "vertical"),
        // Only for direction „Waagerecht“: the number is to the left of title and subtitle, or above them.
        .init(name: "agenda-horizontal-layout", bereich: "Agenda", beschriftung: "Aufbau",
              auswahl: [w("side", "Zahl links"), w("top", "Zahl oben")], standardwert: "side"),
        // Only for direction „Waagerecht“: each entry as wide as its text, or all as wide as the longest.
        .init(name: "agenda-horizontal-width", bereich: "Agenda", beschriftung: "Breite",
              auswahl: [w("content", "Nach Inhalt"), w("equal", "Gleich breit")], standardwert: "content"),
        .init(name: "agenda-numbers", bereich: "Agenda", beschriftung: "Zählweise",
              auswahl: [w("decimal", "1."), w("leading-zero", "01"), w("alpha", "A."), w("dash", "–"),
                        w("custom", "Eigenes Format")], standardwert: "decimal"),
        // Custom format: {n} stands for the number, e.g. „No. {n}“ or „// {n}“; without {n} a fixed character.
        .init(name: "agenda-marker", bereich: "Agenda", beschriftung: "Eigenes Format", auswahl: [], standardwert: "→", maxZeichen: 12),
        .init(name: "agenda-number-size", bereich: "Agenda", beschriftung: "Größe",
              auswahl: [w("sm", "Sm"), w("md", "Md"), w("lg", "Lg"), w("xl", "XL")], standardwert: "lg"),
        .init(name: "agenda-number-color", bereich: "Agenda", beschriftung: "Farbe",
              auswahl: [w("heading", "Überschrift"), w("text", "Text"), w("muted", "Nebentext"), w("accent", "Akzent")],
              standardwert: "heading"),
        .init(name: "agenda-number-font", bereich: "Agenda", beschriftung: "Schrift",
              auswahl: [w("text", "Textschrift"), w("heading", "Überschriftenschrift"), w("code", "Code-Schrift")], standardwert: "text"),
        .init(name: "agenda-background", bereich: "Agenda", beschriftung: "Hintergrund", auswahl: hintergrundOhneBild, standardwert: "color"),

        .init(name: "chart-grid", bereich: "Diagramme", beschriftung: "Hilfslinien",
              auswahl: [w("none", "Keine"), w("dots", "Punkte"), w("dashes", "Striche"), w("solid", "Durchgezogen")], standardwert: "dots"),
    ] + bildEinstellungen

    /// Per area with background image: weaken image and text color on unchanged image (ADR 0029).
    private static var bildEinstellungen: [GestaltungsOption] {
        [("title", "Titelfolie"), ("section", "Section"), ("statement", "Statement"),
         ("content", "Titel + Inhalt"), ("split", "Zwei Spalten"), ("agenda", "Agenda")].flatMap { praefix, bereich in [
            GestaltungsOption(name: "\(praefix)-image-soften", bereich: bereich, beschriftung: "Bild abschwächen",
                              auswahl: [w("on", "An"), w("off", "Aus")], standardwert: "on", festgelegt: ["content", "split", "statement", "agenda"].contains(praefix)),
            GestaltungsOption(name: "\(praefix)-image-color", bereich: bereich, beschriftung: "Textfarbe auf Bild",
                              auswahl: [w("auto", "Automatisch"), w("light", "Hell"), w("dark", "Dunkel")], standardwert: "auto",
                              festgelegt: ["content", "split", "statement", "agenda"].contains(praefix)),
        ] }
    }

    /// Areas in the order of the Theme editor.
    public static let bereiche: [String] = optionen.reduce(into: []) { if !$0.contains($1.bereich) { $0.append($1.bereich) } }

    /// Name of an area in the app language; `bereich` itself remains the German identifier.
    public static func bereichName(_ bereich: String) -> String { Lokalisierung.anzeige(bereich) }

    public static func option(_ name: String) -> GestaltungsOption? {
        optionen.first { $0.name == name }
    }

    /// Areas of the „Vorlagen“ tab in the Theme editor: the guide lines of the charts are in the „Diagramme und Tabellen“ tab.
    /// Only the framed slides (ADR 0047): areas consisting solely of fixed options are missing.
    public static var bereicheInVorlagen: [String] {
        var liste = bereiche.filter { bereich in bereich != "Diagramme" && optionen(im: bereich).contains { !$0.festgelegt } }
        // The Agenda directly follows the Titelfolie, as in the gallery of Vorlagen.
        if let agenda = liste.firstIndex(of: "Agenda"), liste.count > 1, agenda != 1 { liste.insert(liste.remove(at: agenda), at: 1) }
        return liste
    }

    public static func optionen(im bereich: String) -> [GestaltungsOption] {
        optionen.filter { $0.bereich == bereich }
    }

    /// The options that a slide of this Folienart can override (ADR 0054): those of its area, without fixed ones and without the
    /// background including image settings – that is a property of the slide of its own.
    public static func ueberschreibbar(fuer art: Folienart) -> [GestaltungsOption] {
        let bereich: String? = switch art {
        case .titelfolie: "Titelfolie"
        case .section: "Section"
        case .statement: "Statement"
        case .agenda: "Agenda"
        case .standard, .vollbild: nil
        }
        guard let bereich else { return [] }
        return optionen(im: bereich).filter { option in
            !option.festgelegt && gruppe(von: option) != "hintergrund"
        }
    }

    /// Whether a value is valid for the option: from its selection, or for free characters, validly written.
    public static func gueltig(_ wert: String, fuer option: GestaltungsOption) -> Bool {
        option.maxZeichen != nil ? option.gueltigesZeichen(wert) != nil : option.auswahl.contains { $0.wert == wert }
    }

    /// A group of options in the Theme editor.
    public struct Gruppe: Sendable {
        public let kennung: String
        public let optionen: [GestaltungsOption]
        /// Name in the app language.
        public var titel: String { Lokalisierung.anzeige(Self.name(kennung)) }

        static func name(_ kennung: String) -> String {
            switch kennung {
            case "layout": "Layout"
            case "anordnung": "Anordnung"
            case "text": "Text"
            case "zeichen": "Aufzählungszeichen"
            case "hintergrund": "Hintergrund"
            default: "Weitere"
            }
        }
    }

    /// Which group an option belongs to: where something is (layout, arrangement), what the text looks like (text, bullets),
    /// what lies behind it (background).
    static func gruppe(von option: GestaltungsOption) -> String {
        let n = option.name
        if n.hasSuffix("-background") || n.hasSuffix("-background-image") || option.istBildEinstellung { return "hintergrund" }
        if n.hasPrefix("agenda-horizontal") || n == "agenda-direction" { return "anordnung" }
        if n.hasPrefix("agenda-") { return "zeichen" }
        if n.hasSuffix("-align") || n.hasSuffix("-valign") || n.hasSuffix("-gap") { return "layout" }
        if n.hasSuffix("-size") || n.hasSuffix("-weight") || n.hasSuffix("-color") || n.hasSuffix("-font") || n == "nested-lists" { return "text" }
        return "weitere"
    }

    /// The options of an area in groups, in the order layout, arrangement, text, bullets, background.
    public static func gruppen(im bereich: String) -> [Gruppe] {
        let reihenfolge = ["layout", "anordnung", "text", "zeichen", "hintergrund", "weitere"]
        let alle = optionen(im: bereich)
        return reihenfolge.compactMap { kennung in
            let treffer = alle.filter { gruppe(von: $0) == kennung }
            return treffer.isEmpty ? nil : Gruppe(kennung: kennung, optionen: treffer)
        }
    }
}

extension Theme {
    /// The effective value of a Gestaltungsoption: its own, if it belongs to the selection, otherwise the default value.
    public func gestaltung(_ name: String) -> String {
        guard let option = GestaltungsSchema.option(name) else { return gestaltungswerte[name] ?? "" }
        if option.festgelegt { return option.standardwert }
        if option.maxZeichen != nil {
            return gestaltungswerte[name].flatMap(option.gueltigesZeichen) ?? option.standardwert
        }
        // The number of the Agenda used to have 2XL as well; that is too large for a slide, older Themes get XL.
        if name == "agenda-number-size", gestaltungswerte[name] == "2xl" { return "xl" }
        if let eigener = gestaltungswerte[name], option.auswahl.contains(where: { $0.wert == eigener }) { return eigener }
        return option.standardwert
    }

    /// Contrast pairs of the Theme: those of the token schema and those its styling generates – without duplicates.
    /// Inherited tokens without their own value are resolved: without its own callout surface, the text sits on `color-surface`,
    /// and exactly this pair is checked and named in the Befund – not four times the same under a different name.
    public var kontrastpaare: [Kontrastpaar] {
        var gesehen = Set<String>()
        return (TokenSchema.kontrastpaare + Gestaltung.kontrastpaare(fuer: self) + diagrammPaare)
            .map { Kontrastpaar(vordergrund: wirksamesToken($0.vordergrund), hintergrund: wirksamesToken($0.hintergrund),
                                minimum: $0.minimum, grund: $0.grund) }
            .filter { gesehen.insert("\($0.vordergrund)|\($0.hintergrund)").inserted }
    }

    /// Own series colors of the charts (ADR 0045): 3 : 1 against the background (WCAG 1.4.11), and the text on it (values in
    /// stacked bars) 4.5 : 1 in the background color. Inherited series colors are already covered by accent, text, info …
    private var diagrammPaare: [Kontrastpaar] {
        (1...6).flatMap { i -> [Kontrastpaar] in
            guard werte["color-chart-\(i)"] != nil else { return [] }
            return [Kontrastpaar(vordergrund: "color-chart-\(i)", hintergrund: "color-background", minimum: 3),
                    Kontrastpaar(vordergrund: "color-background", hintergrund: "color-chart-\(i)", minimum: 4.5)]
        }
    }

    /// The token whose value actually applies: its own, otherwise the one it inherits from.
    func wirksamesToken(_ name: String) -> String {
        guard let definition = TokenSchema.token(name), let erbt = definition.erbtVon else { return name }
        if let eigener = werte[name], definition.pruefe(eigener) == nil { return name }
        return wirksamesToken(erbt)
    }
}

extension Theme {
    /// The Theme for a slide: that of the deck with the slide's overrides (ADR 0054).
    public func fuer(_ slide: Slide) -> Theme {
        let format = slide.wirksamesFormat
        guard !format.isEmpty else { return self }
        var neu = self
        for (name, wert) in format { neu.gestaltungswerte[name] = wert }
        return neu
    }
}

/// Translates the Gestaltungsoptionen of a Theme into CSS and contrast pairs.
public enum Gestaltung {
    /// CSS of the slides with overrides for the export (ADR 0054): only the rules that differ from those of the Theme, scoped
    /// to the slide (`data-format`), as with the background. Slides without overrides contribute nothing.
    public static func folienCss(fuer deck: Deck) -> String {
        let grundlage = Set(css(fuer: deck.theme).split(separator: "\n").map(String.init))
        var bloecke: [String] = []
        for (index, slide) in deck.slides.enumerated() where !slide.wirksamesFormat.isEmpty {
            let regeln = css(fuer: deck.theme.fuer(slide)).split(separator: "\n").map(String.init)
                .filter { !grundlage.contains($0) && !$0.hasPrefix("/*") }
            bloecke += regeln.map { begrenzt($0, aufFolie: index + 1) }
        }
        return bloecke.joined(separator: "\n")
    }

    /// Prefixes every selector of a rule with `section[data-format="n"]`; rules that refer to the slide itself get the attribute.
    private static func begrenzt(_ regel: String, aufFolie nummer: Int) -> String {
        guard let klammer = regel.range(of: " { ") else { return regel }
        let folie = #"section[aria-roledescription][data-format="\#(nummer)"]"#
        let selektoren = obersteEbene(String(regel[..<klammer.lowerBound]))
            .map { selektor -> String in
                if selektor.hasPrefix("section[aria-roledescription]") {
                    return folie + selektor.dropFirst("section[aria-roledescription]".count)
                }
                return folie + " " + selektor
            }
        return selektoren.joined(separator: ", ") + regel[klammer.lowerBound...]
    }

    /// Splits at commas outside parentheses (`:is(a, b)` stays whole).
    private static func obersteEbene(_ selektoren: String) -> [String] {
        var teile: [String] = [], aktuell = "", tiefe = 0
        for zeichen in selektoren {
            if zeichen == "(" || zeichen == "[" { tiefe += 1 }
            if zeichen == ")" || zeichen == "]" { tiefe -= 1 }
            if zeichen == ",", tiefe == 0 { teile.append(aktuell.trimmingCharacters(in: .whitespaces)); aktuell = "" } else { aktuell.append(zeichen) }
        }
        teile.append(aktuell.trimmingCharacters(in: .whitespaces))
        return teile.filter { !$0.isEmpty }
    }

    /// Colors of a surface on which a Vorlage sits.
    struct Flaeche {
        /// Token of the surface; empty for a custom background.
        let hintergrund: String
        /// CSS value for `background`.
        let css: String
        let text: String
        let ueberschrift: String
        let nebentext: String
        /// Own color or own gradient of the Theme (ADR 0012).
        var eigener: Hintergrund? = nil

        init(_ wahl: String) {
            switch wahl {
            case "surface":
                (hintergrund, text, ueberschrift, nebentext) = ("color-surface", "color-text", "color-heading", "color-text-muted")
            case "accent":
                (hintergrund, text, ueberschrift, nebentext) = ("color-accent", "color-on-accent", "color-on-accent", "color-on-accent")
            default:
                (hintergrund, text, ueberschrift, nebentext) = ("color-background", "color-text", "color-heading", "color-text-muted")
            }
            css = "var(--\(hintergrund))"
        }

        /// Custom background: text colors chosen automatically, as on a slide.
        init(eigener: Hintergrund, theme: Theme) {
            hintergrund = ""
            css = eigener.cssWert ?? "var(--color-background)"
            self.eigener = eigener
            if eigener.besteSchriftfarben(fuer: theme) == .aufAkzent {
                (text, ueberschrift, nebentext) = ("color-on-accent", "color-on-accent", "color-on-accent")
            } else {
                (text, ueberschrift, nebentext) = ("color-text", "color-heading", "color-text-muted")
            }
        }

        /// The surface of a Vorlage in the Theme, e.g. `title` for the Titelfolie. Background color, surface and accent
        /// keep their fixed text colors and contrast pairs; with an image, the text sits on the background color.
        static func von(_ theme: Theme, _ praefix: String) -> Flaeche {
            guard let eigener = theme.eigenerHintergrund("\(praefix)-background") else { return Flaeche("background") }
            if eigener.art == .farbe, let token = Hintergrund.token(in: eigener.farben[0]),
               ["color-background", "color-surface", "color-accent"].contains(token) {
                return Flaeche(String(token.dropFirst(6)))
            }
            return Flaeche(eigener: eigener, theme: theme)
        }

        /// Colors on which the text sits: the token value or the samples of the gradient.
        func grund(_ theme: Theme) -> [Farbe] {
            eigener?.proben(fuer: theme) ?? Farbe(css: theme.wert(hintergrund)).map { [$0] } ?? []
        }
    }

    /// Title size as a step; unknown values count as `standard`.
    private static func stufe(_ wert: String, standard: Groessenstufe) -> Groessenstufe {
        Groessenstufe(rawValue: wert) ?? standard
    }

    /// Size of subtitle or kicker: `lg` for the standard title, one step more or less per step of the title,
    /// never smaller than the base size.
    private static func mitwachsendeGroesse(_ titel: String, standard: Groessenstufe, schritte: Int = 0) -> String {
        let titelStufe = stufe(titel, standard: standard)
        let abstand = Groessenstufe.allCases.firstIndex(of: titelStufe)! - Groessenstufe.allCases.firstIndex(of: standard)!
        return "var(\(Groessenstufe.lg.verschoben(um: abstand + schritte, untergrenze: .md).token))"
    }

    private static func ausrichtung(_ waagrecht: String, _ senkrecht: String) -> String {
        let (items, text) = waagrecht == "start" ? ("flex-start", "left") : ("center", "center")
        let justify = switch senkrecht {
        case "top": "flex-start"
        case "bottom": "flex-end"
        default: "center"
        }
        return "align-items: \(items); text-align: \(text); justify-content: \(justify);"
    }

    /// CSS of the Gestaltung; comes after the base style in the scaffold and overrides it.
    public static func css(fuer theme: Theme) -> String {
        let g = theme.gestaltung
        var zeilen = ["/* Theme styling (ADR 0009) */"]

        // Titelfolie, Section and Statement
        for (klasse, praefix, senkrechtOption) in [("title-slide", "title", "title-valign"), ("section", "section", "section-valign"),
                                                   ("statement", "statement", nil)] {
            let f = Flaeche.von(theme, praefix)
            let senkrecht = senkrechtOption.map(g) ?? "middle"
            zeilen.append(".\(klasse) { background: \(f.css); color: var(--\(f.text)); \(ausrichtung(g("\(praefix)-align"), senkrecht)) }")
            zeilen.append(".\(klasse) h2 { color: var(--\(f.ueberschrift)); font-size: var(\(stufe(g("\(praefix)-size"), standard: .xxxl).token)); }")
            if let staerke = ["title", "section"].contains(praefix) ? g("\(praefix)-weight") : nil, staerke != "theme" {
                zeilen.append(".\(klasse) h2 { font-weight: \(staerke); }")
            }
            zeilen.append(".\(klasse) p { color: var(--\(f.nebentext)); }")
            zeilen.append(".\(klasse) a, .\(klasse) code { color: inherit; }")
        }
        let sectionFlaeche = Flaeche.von(theme, "section")
        let dachzeileFarbe = switch g("section-kicker-color") {
        case "accent": "color-accent"
        case "muted": sectionFlaeche.nebentext
        default: sectionFlaeche.text
        }
        let dachzeileSchrift = g("section-kicker-font") == "code" ? "var(--font-code)" : "inherit"
        // Also in the box (ADR 0029): kicker and title then sit in a <div class="box">.
        zeilen.append(".section > p:first-child, .section > .box > p:first-child { color: var(--\(dachzeileFarbe)); font-family: \(dachzeileSchrift); }")
        zeilen.append(".section > p:first-child, .section > .box > p:first-child { font-size: \(mitwachsendeGroesse(g("section-size"), standard: .xxxl)); }")

        // Background image on Titelfolie, Section and Statement: weakened with veil in the surface of the Vorlage,
        // opacity computed for the worst case; unchanged (data-image-plain) without veil (ADR 0029).
        let abgeschwaecht = "section[aria-roledescription]:has(> img.background):not([data-image-plain])"
        for (klasse, praefix, zusatz) in [("title-slide", "title", g("subtitle-color") == "accent"),
                                          ("section", "section", g("section-kicker-color") == "accent"),
                                          ("statement", "statement", false)] {
            let f = Flaeche.von(theme, praefix)
            let deckkraft = schleierDeckkraft(fuer: theme, flaeche: f, mitAkzent: zusatz)
            zeilen.append("section[aria-roledescription]:has(> img.background) > .\(klasse) { background: transparent; }")
            zeilen.append("\(abgeschwaecht) > .\(klasse)::before { content: \"\"; position: absolute; inset: 0; background: \(f.css); opacity: \(deckkraft); }")
            zeilen.append("section[aria-roledescription]:has(> img.background) > .\(klasse) > * { position: relative; }")
        }

        // Background image on all other slides: weakened with veil over the whole slide (ADR 0015, 0029).
        zeilen.append("\(abgeschwaecht):not(:has(> .title-slide, > .section, > .statement))::after { content: \"\"; position: absolute; inset: 0; background: var(--color-background); opacity: \(inhaltsSchleierDeckkraft(fuer: theme)); z-index: 0; pointer-events: none; }")

        // Agenda
        let inhalt = switch g("agenda-numbers") {
        case "leading-zero": #"counter(agenda, decimal-leading-zero) / """#
        case "alpha": #"counter(agenda, upper-alpha) "." / """#
        case "dash": #""–" / """#
        case "custom": agendaFormat(g("agenda-marker"))
        default: #"counter(agenda) "." / """#
        }
        // The Agenda sits on its own background (color or gradient); the text colors follow it.
        let af = Flaeche.von(theme, "agenda")
        let agendaFolie = "section[aria-roledescription]:has(.agenda)"
        zeilen.append("\(agendaFolie) { background: \(af.css); color: var(--\(af.text)); }")
        zeilen.append("\(agendaFolie) h2 { color: var(--\(af.ueberschrift)); }")
        zeilen.append("\(agendaFolie) .agenda > li > p, \(agendaFolie) hgroup > p { color: var(--\(af.nebentext)); }")
        let nummernFarbe = switch g("agenda-number-color") {
        case "accent": "color-accent"
        case "text": af.text
        case "muted": af.nebentext
        default: af.ueberschrift
        }
        let nummernSchrift = switch g("agenda-number-font") {
        case "code": "var(--font-code)"
        case "heading": "var(--font-heading)"
        default: "inherit"
        }
        zeilen.append(".agenda > li::before { content: \(inhalt); color: var(--\(nummernFarbe)); font-family: \(nummernSchrift); }")
        // Vertical and horizontal have the same entry, only the arrangement of the entries differs: the size step
        // determines the title (0.6 of it, bold); the subtitle is 0.8 of the title, the number to its left 3.2 times as large as the
        // title – the digit is only about 0.7 as tall as its font and then reaches roughly across title and subtitle.
        // This way everything grows and shrinks together, and the number is always clearly larger than the text.
        let zahlStufe = "var(--size-\(g("agenda-number-size")))"
        let waagerecht = g("agenda-direction") == "horizontal"
        if waagerecht {
            // Horizontal: the entries sit side by side, left-aligned, with the column gap (48 px) between them; vertically the block gap (32 px) sits between the entries.
            let abstand = "gap: var(--space-gap); font-size: calc(\(zahlStufe) * 0.6);"
            if g("agenda-horizontal-width") == "equal" {
                // All as wide as the longest entry (does not wrap, agendas are short).
                zeilen.append(".agenda { display: grid; grid-auto-flow: column; grid-auto-columns: 1fr; width: max-content; max-width: 100%; \(abstand) }")
            } else {
                // Each as wide as its text, the same gap everywhere; too many wrap into the next line.
                zeilen.append(".agenda { display: flex; flex-direction: row; flex-wrap: wrap; \(abstand) }")
            }
            // Each entry sits on one line and is never truncated. The title is bold, the subtitle normal.
            zeilen.append(".agenda > li { align-items: center; white-space: nowrap; font-weight: 700; }")
        } else {
            zeilen.append(".agenda { font-size: calc(\(zahlStufe) * 0.6); gap: var(--space-block); }")
            zeilen.append(".agenda > li { align-items: center; font-weight: 700; }")
        }
        if waagerecht, g("agenda-horizontal-layout") == "top" {
            // Number on top: one column, the number above title and subtitle.
            zeilen.append(".agenda > li { grid-template-columns: minmax(0, 1fr); row-gap: 0.15em; }")
            zeilen.append(".agenda > li::before { grid-row: auto; grid-column: 1; font-size: 2.2em; line-height: 1; }")
            zeilen.append(".agenda > li > p { grid-column: 1; font-size: 0.8em; font-weight: 400; }")
        } else {
            // Number on the left: title and subtitle sit as a block next to the number, a lone title centered on it.
            zeilen.append(".agenda > li::before { grid-row: 1; align-self: center; font-size: 3.2em; line-height: 0.75; min-width: 1em; }")
            zeilen.append(".agenda > li:has(> p)::before { grid-row: 1 / span 2; }")
            zeilen.append(".agenda > li > p { font-size: 0.8em; font-weight: 400; }")
        }
        // Without a subtitle in the whole list the title gets larger (1.5 times); the number keeps its size.
        zeilen.append(".agenda:not(:has(> li > p)) { font-size: calc(\(zahlStufe) * 0.9); }")
        let zahlOhneUntertitel = waagerecht && g("agenda-horizontal-layout") == "top" ? "1.5em" : "2.1em"
        zeilen.append(".agenda:not(:has(> li > p)) > li::before { font-size: \(zahlOhneUntertitel); }")

        // Title + Content: Folientitel at the top of every ordinary slide
        let titelOben = "section[aria-roledescription] > h2, section[aria-roledescription] > hgroup"
        zeilen.append("\(titelOben) { text-align: \(g("content-title-align") == "center" ? "center" : "left"); }")
        zeilen.append("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup > h2 { font-size: var(\(stufe(g("content-title-size"), standard: .xxl).token)); }")

        // Subtitle: size fixed (base style), color and font are selectable.
        func untertitelFarbe(_ f: Flaeche) -> String {
            switch g("subtitle-color") {
            case "accent": "color-accent"
            case "text": f.text
            default: f.nebentext
            }
        }
        // Subtitle: each paragraph in the <hgroup>, before or after the title (ADR 0072).
        zeilen.append("hgroup > p { color: var(--\(Flaeche("background").nebentext)); }")
        zeilen.append(".title-slide hgroup > p { color: var(--\(untertitelFarbe(Flaeche.von(theme, "title")))); }")
        let untertitelSchrift = switch g("subtitle-font") {
        case "code": "var(--font-code)"
        case "heading": "var(--font-heading)"
        default: "inherit"
        }
        zeilen.append(".title-slide hgroup > p { font-family: \(untertitelSchrift); }")
        zeilen.append(".title-slide hgroup > p { font-size: \(mitwachsendeGroesse(g("title-size"), standard: .xxxl, schritte: -1)); }")
        zeilen.append("section[aria-roledescription] > hgroup > p { font-size: \(mitwachsendeGroesse(g("content-title-size"), standard: .xxl, schritte: -1)); }")
        if g("nested-lists") == "smaller" {
            // One step of the scale smaller per level, never below 24 px; hierarchies stay equally large.
            zeilen.append("li > ul, li > ol { font-size: max(24px, calc(1em / var(--size-scale))); }")
            zeilen.append(".hierarchy ul, .hierarchy ol { font-size: inherit; }")
        }

        // Two columns
        let abstand = switch g("split-gap") {
        case "narrow": "calc(var(--space-gap) * 0.5)"
        case "wide": "calc(var(--space-gap) * 1.5)"
        default: "var(--space-gap)"
        }
        let spalten = Klassen.spaltenSelektor
        zeilen.append("\(spalten) { gap: \(abstand); }")

        // Callout style Rahmen (ADR 0025): fine line all around in the variant color instead of the stripe, in the border weight of the boxes;
        // „Ohne“: neither stripe nor border, the tinted surface and the symbol show the kind.
        let calloutStil = CalloutStil(rawValue: theme.wert("callout-style")) ?? .streifen
        if calloutStil != .streifen {
            for v in CalloutVariante.allCases.map(\.rawValue) {
                zeilen.append(calloutStil == .rahmen
                    ? ".callout-\(v) { box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-\(v)); border: var(--border-width) solid var(--color-\(v)); }"
                    : ".callout-\(v) { box-shadow: none; }")
            }
        }

        zeilen += tabellenCSS(theme)

        // Charts: shape of the guide lines; the ends follow the radius of the boxes (zero = square, otherwise round; ADR 0043).
        let rund = FolienGeruest.radius(in: theme) > 0
        let enden = rund ? "round" : "butt"
        // Capped: a thick line weight of the Theme would let the guide lines overwhelm the axis labels.
        let breite = "min(var(--line-width), 2px)"
        zeilen.append(".chart .nulllinie { stroke-linecap: \(enden); }")
        switch g("chart-grid") {
        case "none":
            zeilen.append(".chart .gitter { display: none; }")
        case "solid":
            zeilen.append(".chart .gitter { stroke-dasharray: none; }")
        case "dashes":
            zeilen.append(".chart .gitter { stroke-dasharray: calc(\(breite) * 3) calc(\(breite) * 4); stroke-linecap: \(enden); }")
        default:
            // Dots: with round ends a stroke of length zero whose cap draws the dot.
            zeilen.append(rund
                ? ".chart .gitter { stroke-dasharray: 0 calc(\(breite) * 4); stroke-linecap: round; }"
                : ".chart .gitter { stroke-dasharray: \(breite) calc(\(breite) * 3); stroke-linecap: butt; }")
        }

        return zeilen.map { "  " + $0 }.joined(separator: "\n")
    }

    /// Opacity of the veil in the surface color: just strong enough that text, secondary text and heading
    /// (and, if needed, the accent color) keep their minimum contrast even when the image at that spot
    /// is pure white or pure black. Blended as in the browser, in sRGB.
    public static func schleierDeckkraft(fuer theme: Theme, flaeche: String) -> String {
        let g = theme.gestaltung
        let akzent = (g("section-kicker-color") == "accent" && Flaeche.von(theme, "section").hintergrund == "color-\(flaeche)")
            || (g("subtitle-color") == "accent" && Flaeche.von(theme, "title").hintergrund == "color-\(flaeche)")
        return schleierDeckkraft(fuer: theme, flaeche: flaeche, mitAkzent: akzent)
    }

    static func schleierDeckkraft(fuer theme: Theme, flaeche wahl: String, mitAkzent: Bool) -> String {
        schleierDeckkraft(fuer: theme, flaeche: Flaeche(wahl), mitAkzent: mitAkzent)
    }

    /// With a custom gradient every spot counts: the opacity suffices for the weakest.
    static func schleierDeckkraft(fuer theme: Theme, flaeche f: Flaeche, mitAkzent: Bool) -> String {
        var anforderungen: [(String, Double)] = [(f.text, 4.5), (f.nebentext, 4.5), (f.ueberschrift, 3)]
        if mitAkzent { anforderungen.append(("color-accent", 4.5)) }
        return deckkraft(theme, gruende: f.grund(theme), anforderungen: anforderungen)
    }

    /// Veil over the whole slide in the background color: text, secondary text, links 4.5 : 1, headings and lines 3 : 1,
    /// the accent color 4.5 : 1 where the Gestaltung uses it as a text color on the slide (ADR 0015).
    public static func inhaltsSchleierDeckkraft(fuer theme: Theme) -> String {
        var anforderungen: [(String, Double)] = [("color-text", 4.5), ("color-text-muted", 4.5), ("color-link", 4.5),
                                                  ("color-heading", 3), ("color-border", 3)]
        if theme.gestaltung("agenda-number-color") == "accent" {
            anforderungen.append(("color-accent", 4.5))
        }
        return deckkraft(theme, gruende: Farbe(css: theme.wert("color-background")).map { [$0] } ?? [], anforderungen: anforderungen)
    }

    /// Smallest opacity at which all requirements hold over pure white and pure black.
    private static func deckkraft(_ theme: Theme, gruende: [Farbe], anforderungen: [(String, Double)]) -> String {
        guard !gruende.isEmpty else { return "1" }
        let farben = anforderungen.compactMap { name, minimum in Farbe(css: theme.wert(name)).map { ($0, minimum) } }
        func reicht(_ a: Double) -> Bool {
            gruende.allSatisfy { grund in
                [0.0, 255.0].allSatisfy { bild in
                    func k(_ x: Int) -> Int { Int((a * Double(x) + (1 - a) * bild).rounded()) }
                    let unten = Farbe(rot: k(grund.rot), gruen: k(grund.gruen), blau: k(grund.blau))
                    return farben.allSatisfy { $0.0.kontrast(zu: unten) >= $0.1 }
                }
            }
        }
        // Smallest opacity in hundredths, plus some reserve for rounding and image edges.
        guard let minimal = (0...100).first(where: { reicht(Double($0) / 100) }) else { return "1" }
        let wert = min(100, minimal + 3)
        return wert == 100 ? "1" : String(format: "%.2f", Double(wert) / 100)
    }

    /// Color pairs that only arise through the Gestaltung; each names the option that causes it.
    /// `content` value of the bullets of an Agenda with a custom format: `{n}` is the number, everything else stays as it is.
    /// Without `{n}` a fixed character. The format is validated (no quotes, backslashes or parentheses).
    static func agendaFormat(_ format: String) -> String {
        guard let platzhalter = format.range(of: "{n}") else { return "\"\(format)\" / \"\"" }
        let davor = String(format[..<platzhalter.lowerBound]), danach = String(format[platzhalter.upperBound...])
        return (davor.isEmpty ? "" : "\"\(davor)\" ") + "counter(agenda)" + (danach.isEmpty ? "" : " \"\(danach)\"") + " / \"\""
    }

    /// Table lines (ADR 0062): header row and row header thick in heading color, all others thin in the grid color.
    /// The Matrix consists of individual boxes: its headers are only labels (ADR 0062).
    private static func tabellenCSS(_ theme: Theme) -> [String] {
        let alleDick = theme.wert("table-lines-weight") == TabellenLinienstaerke.alle.wert
        let dick = "max(var(--border-width), var(--line-width))"
        let duenn = alleDick ? dick : "1px"
        let t = "table:not(.matrix)"
        let kopf = "var(--color-heading)"
        var z = ["/* Table lines: \(alleDick ? "all thick" : "header thick") */",
                 "\(t) { border: 0; }",
                 "\(t) :is(th, td) { border-bottom: \(duenn) solid var(--color-chart-grid); }"]
        z += ["\(t) > :is(tbody, tfoot):last-of-type > tr:last-child > :is(th, td) { border-bottom: 0; }",
              "\(t) th { background: none; color: \(kopf); }",
              "\(t) th[scope=\"col\"] { border-bottom: \(dick) solid \(kopf); }",
              "\(t) th[scope=\"row\"] { border-right: \(dick) solid \(kopf); }",
              // The line of the row header runs through the header row: the first header cell carries it as well.
              "\(t):has(th[scope=\"row\"]) tr:has(> th[scope=\"col\"]) > th[scope=\"col\"]:first-child { border-right: \(dick) solid \(kopf); }",
              // The empty cell at the top left belongs to both headers: it carries the lines of header row and row header.
              "\(t) tr:has(> th[scope=\"col\"]) > td:empty:first-child { border-bottom: \(dick) solid \(kopf); border-right: \(dick) solid \(kopf); }",
              ".matrix th { background: none; color: \(kopf); border: 0; border-radius: 0; }"]
        return z
    }

    static func kontrastpaare(fuer theme: Theme) -> [Kontrastpaar] {
        let g = theme.gestaltung
        var paare: [Kontrastpaar] = []
        for (praefix, bereich) in [("title", "Titelfolie"), ("section", "Section"), ("statement", "Statement"), ("agenda", "Agenda")] {
            let f = Flaeche.von(theme, praefix)
            // Custom backgrounds are checked by `Theme.hintergrundProbleme` at every spot.
            guard f.eigener == nil else { continue }
            let grund = "\(bereich): Hintergrund"
            paare.append(.init(vordergrund: f.ueberschrift, hintergrund: f.hintergrund, minimum: 3, grund: grund))
            paare.append(.init(vordergrund: f.text, hintergrund: f.hintergrund, minimum: 4.5, grund: grund))
            paare.append(.init(vordergrund: f.nebentext, hintergrund: f.hintergrund, minimum: 4.5, grund: grund))
        }
        if g("section-kicker-color") == "accent", Flaeche.von(theme, "section").eigener == nil {
            paare.append(.init(vordergrund: "color-accent", hintergrund: Flaeche.von(theme, "section").hintergrund,
                               minimum: 4.5, grund: "Section: Dachzeile"))
        }
        if g("agenda-number-color") == "accent" {
            let af = Flaeche.von(theme, "agenda")
            if af.eigener == nil {
                paare.append(.init(vordergrund: "color-accent", hintergrund: af.hintergrund, minimum: 4.5, grund: "Agenda: Aufzählungszeichen"))
            }
        }
        if g("subtitle-color") == "accent" {
            if Flaeche.von(theme, "title").eigener == nil {
                paare.append(.init(vordergrund: "color-accent", hintergrund: Flaeche.von(theme, "title").hintergrund,
                                   minimum: 4.5, grund: "Titelfolie: Farbe des Untertitels"))
            }
        }
        return paare
    }
}

extension GestaltungsSchema {
    /// Slide for the preview of an area in the Theme editor.
    /// Sample image for the preview of box and veil: colorful gradient as an embedded SVG, not a medium.
    static let beispielbild = "data:image/svg+xml;charset=utf-8,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 9' preserveAspectRatio='none'%3E%3Cdefs%3E%3ClinearGradient id='g' x1='0' y1='0' x2='1' y2='1'%3E%3Cstop offset='0' stop-color='%23f9d36b'/%3E%3Cstop offset='0.5' stop-color='%2329c7ac'/%3E%3Cstop offset='1' stop-color='%23142a66'/%3E%3C/linearGradient%3E%3C/defs%3E%3Crect width='16' height='9' fill='url(%23g)'/%3E%3Ccircle cx='12' cy='3' r='2.5' fill='%23ffffff' fill-opacity='0.8'/%3E%3C/svg%3E"

    /// The same sample image for previews in the app, e.g. in the element gallery.
    public static var beispielbildURL: String { beispielbild }

    public static func musterfolie(fuer bereich: String, mitHintergrundbild: Bool) -> Slide {
        let slide = musterfolie(fuer: bereich)
        guard mitHintergrundbild else { return slide }
        return Slide(id: slide.id, html: slide.html, hintergrund: .bild(beispielbild))
    }

    /// - Parameter agendaGleichBreit: For the Agenda with „Gleich breit“ entries of similar length, otherwise clearly different lengths –
    ///   so the difference between the two widths is visible in the preview. `agendaMitUntertitel`: without subtitle only the titles.
    public static func musterfolie(fuer bereich: String, agendaGleichBreit: Bool = false, agendaMitUntertitel: Bool = true) -> Slide {
        // Texts in the app language: the preview belongs to the interface, not to a deck.
        func w(_ text: String) -> String { Lokalisierung.anzeige(text) }
        // Agenda: „Gleich breit“ with entries of similar length, „Nach Inhalt“ with clearly different lengths (title, subtitle).
        func agendaHTML() -> String {
            let punkte: [(String, String?)] = agendaGleichBreit
                ? [("Async/Await", "Ohne Callbacks"), ("Task Groups", "Strukturiert"), ("Fehlerfälle", "Sauber beenden"), ("Diskussion", "Offene Punkte")]
                : [("Async/Await", "Ohne Callbacks"), ("Tasks", "Parallel"), ("Fehlerbehandlung", "Sicher scheitern"), ("Fragen", nil)]
            let liste = punkte.map { titel, untertitel in
                "<li>\(w(titel))" + (agendaMitUntertitel ? untertitel.map { "<p>\(w($0))</p>" } ?? "" : "") + "</li>"
            }.joined()
            return "<h2>\(w("Agenda"))</h2><ol>\(liste)</ol>"
        }
        // Content as from a developer talk, matching the sample slides of the token groups.
        let html: String = switch bereich {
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
        let art: Folienart = switch bereich {
        case "Titelfolie": .titelfolie
        case "Section": .section
        case "Statement": .statement
        case "Agenda": .agenda
        default: .standard
        }
        return Slide(id: "muster-\(bereich)", html: html, folienart: art)
    }
}
