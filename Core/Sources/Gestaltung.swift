import Foundation

/// Eine Gestaltungsoption: Auswahl aus wenigen Möglichkeiten, mit der ein Theme das Aussehen einer Vorlage
/// oder eines Bausteins festlegt. Nur Tokens, kein eigenes CSS (ADR 0009).
public struct GestaltungsOption: Equatable, Sendable {
    public struct Wahl: Equatable, Sendable {
        public let wert: String
        public let name: String
        /// Name in der App-Sprache.
        public var titel: String { Lokalisierung.anzeige(name) }
    }

    /// Schlüssel im Theme, z. B. `section-background`.
    public let name: String
    /// Gruppe im Theme-Editor, z. B. „Section“.
    public let bereich: String
    /// Bezeichnung im Theme-Editor, z. B. „Hintergrund“.
    public let beschriftung: String
    /// Beschriftung in der App-Sprache.
    public var titel: String { Lokalisierung.anzeige(beschriftung) }
    public let auswahl: [Wahl]
    public let standardwert: String
    /// Bei freiem Zeichen statt Auswahl: höchstens so viele Zeichen (nur Gestaltung, wird nicht vorgelesen).
    public var maxZeichen: Int? = nil
    /// Fest vorgegeben (ADR 0047): Freie Folien haben im Theme keine Layoutoptionen. Der Wert ist immer der Standardwert,
    /// gespeicherte Werte älterer Themes werden ignoriert, und der Theme-Editor zeigt die Option nicht.
    public var festgelegt: Bool = false

    /// Einstellung zum Hintergrundbild eines Bereichs (Bild abschwächen, Textfarbe auf Bild, ADR 0029): steht im
    /// Theme-Editor beim Bild, nicht als eigene Zeile.
    public var istBildEinstellung: Bool { name.hasSuffix("-image-soften") || name.hasSuffix("-image-color") }

    /// Prüft einen frei eingegebenen Wert; `nil`, wenn er nicht taugt.
    func gueltigesZeichen(_ wert: String) -> String? {
        guard let maxZeichen else { return nil }
        let w = wert.trimmingCharacters(in: .whitespaces)
        // `{n}` ist der Platzhalter der Zahl; andere geschweifte Klammern sind nicht erlaubt.
        let ohnePlatzhalter = w.replacingOccurrences(of: "{n}", with: "")
        guard (1...maxZeichen).contains(w.count),
              !ohnePlatzhalter.contains(where: { "\"\\{}<>;'".contains($0) || $0.isNewline }) else { return nil }
        return w
    }
}

/// Die von der App fest vorgegebenen Gestaltungsoptionen. Eine neue Option ist ein neuer Eintrag hier
/// samt ihrem CSS und ihren Kontrastpaaren in `Gestaltung`.
public enum GestaltungsSchema {
    private static func w(_ wert: String, _ name: String) -> GestaltungsOption.Wahl { .init(wert: wert, name: name) }

    private static let hintergrund = [w("color", "Farbe"), w("gradient", "Verlauf"), w("image", "Bild")]
    /// Farbe und Verlauf gibt es für jeden Folientyp, ein Bild nur für Titelfolie und Section.
    private static let hintergrundOhneBild = [w("color", "Farbe"), w("gradient", "Verlauf")]
    private static let waagrecht = [w("start", "Links"), w("center", "Mittig")]
    private static let senkrecht = [w("top", "Oben"), w("middle", "Mitte"), w("bottom", "Unten")]
    /// Titelgrößen als Stufen der Typo-Skala (ADR 0018).
    private static let groesse = [Groessenstufe.xxl, .xxxl, .xxxxl].map { w($0.rawValue, $0.anzeige) }
    /// Inhaltsvorlagen: Bild mit Schleier über die ganze Folie (ADR 0015).
    private static let ohneBild = [w("none", "Ohne"), w("image", "Bild")]

    /// Stärke des Titels: „theme“ übernimmt die Stärke der Überschriften aus dem Theme.
    private static let staerke = [w("theme", "Wie im Theme"), w("400", "Normal"), w("500", "Mittel"), w("600", "Halbfett"),
                                  w("700", "Fett"), w("800", "Extrafett")]

    public static let optionen: [GestaltungsOption] = [
        .init(name: "title-background", bereich: "Titelfolie", beschriftung: "Hintergrund", auswahl: hintergrund, standardwert: "color"),
        .init(name: "title-align", bereich: "Titelfolie", beschriftung: "Ausrichtung", auswahl: waagrecht, standardwert: "center"),
        .init(name: "title-valign", bereich: "Titelfolie", beschriftung: "Vertikale Lage", auswahl: senkrecht, standardwert: "middle"),
        .init(name: "title-size", bereich: "Titelfolie", beschriftung: "Titelgröße", auswahl: groesse, standardwert: "3xl"),
        .init(name: "title-weight", bereich: "Titelfolie", beschriftung: "Stärke des Titels", auswahl: staerke, standardwert: "theme"),

        // Freie Folien (Titel + Inhalt, Zwei Spalten): fest vorgegeben, kein Bereich im Theme-Editor (ADR 0047).
        .init(name: "content-title-align", bereich: "Titel + Inhalt", beschriftung: "Ausrichtung des Titels", auswahl: waagrecht, standardwert: "start", festgelegt: true),
        .init(name: "content-title-size", bereich: "Titel + Inhalt", beschriftung: "Titelgröße", auswahl: groesse, standardwert: "2xl", festgelegt: true),
        .init(name: "content-background-image", bereich: "Titel + Inhalt", beschriftung: "Hintergrundbild", auswahl: ohneBild, standardwert: "none", festgelegt: true),
        .init(name: "nested-lists", bereich: "Titel + Inhalt", beschriftung: "Verschachtelte Listen",
              auswahl: [w("same", "Gleich groß"), w("smaller", "Kleiner je Ebene")], standardwert: "smaller", festgelegt: true),
        .init(name: "split-gap", bereich: "Zwei Spalten", beschriftung: "Abstand", auswahl: [w("narrow", "Eng"), w("normal", "Normal"), w("wide", "Weit")], standardwert: "normal", festgelegt: true),
        .init(name: "split-background-image", bereich: "Zwei Spalten", beschriftung: "Hintergrundbild", auswahl: ohneBild, standardwert: "none", festgelegt: true),
        // Der Untertitel der Titelfolie ist gerahmt: Seine Farbe wählt das Theme.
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
        // Nur bei Richtung „Waagerecht“: Die Zahl steht links neben Titel und Untertitel oder darüber.
        .init(name: "agenda-horizontal-layout", bereich: "Agenda", beschriftung: "Aufbau",
              auswahl: [w("side", "Zahl links"), w("top", "Zahl oben")], standardwert: "side"),
        // Nur bei Richtung „Waagerecht“: jeder Eintrag so breit wie sein Text oder alle so breit wie der längste.
        .init(name: "agenda-horizontal-width", bereich: "Agenda", beschriftung: "Breite",
              auswahl: [w("content", "Nach Inhalt"), w("equal", "Gleich breit")], standardwert: "content"),
        .init(name: "agenda-numbers", bereich: "Agenda", beschriftung: "Zählweise",
              auswahl: [w("decimal", "1."), w("leading-zero", "01"), w("alpha", "A."), w("dash", "–"),
                        w("custom", "Eigenes Format")], standardwert: "decimal"),
        // Eigenes Format: {n} steht für die Zahl, z. B. „No. {n}“ oder „// {n}“; ohne {n} ein festes Zeichen.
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

    /// Je Bereich mit Hintergrundbild: Bild abschwächen und Textfarbe auf unverändertem Bild (ADR 0029).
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

    /// Bereiche in der Reihenfolge des Theme-Editors.
    public static let bereiche: [String] = optionen.reduce(into: []) { if !$0.contains($1.bereich) { $0.append($1.bereich) } }

    /// Name eines Bereichs in der App-Sprache; `bereich` selbst bleibt die deutsche Kennung.
    public static func bereichName(_ bereich: String) -> String { Lokalisierung.anzeige(bereich) }

    public static func option(_ name: String) -> GestaltungsOption? {
        optionen.first { $0.name == name }
    }

    /// Bereiche des Reiters „Vorlagen“ im Theme-Editor: Die Hilfslinien der Diagramme stehen im Reiter „Diagramme und Tabellen“.
    /// Es sind nur die gerahmten Folien (ADR 0047): Bereiche, die allein aus festen Optionen bestehen, fehlen.
    public static var bereicheInVorlagen: [String] {
        var liste = bereiche.filter { bereich in bereich != "Diagramme" && optionen(im: bereich).contains { !$0.festgelegt } }
        // Die Agenda folgt gleich auf die Titelfolie, wie in der Galerie der Vorlagen.
        if let agenda = liste.firstIndex(of: "Agenda"), liste.count > 1, agenda != 1 { liste.insert(liste.remove(at: agenda), at: 1) }
        return liste
    }

    public static func optionen(im bereich: String) -> [GestaltungsOption] {
        optionen.filter { $0.bereich == bereich }
    }

    /// Die Optionen, die eine Folie dieser Folienart überschreiben kann (ADR 0054): die ihres Bereichs, ohne feste und ohne den
    /// Hintergrund samt Bildeinstellungen – der ist eine eigene Eigenschaft der Folie.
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

    /// Ob ein Wert für die Option gilt: aus ihrer Auswahl, oder bei freiem Zeichen gültig geschrieben.
    public static func gueltig(_ wert: String, fuer option: GestaltungsOption) -> Bool {
        option.maxZeichen != nil ? option.gueltigesZeichen(wert) != nil : option.auswahl.contains { $0.wert == wert }
    }

    /// Eine Gruppe von Optionen im Theme-Editor.
    public struct Gruppe: Sendable {
        public let kennung: String
        public let optionen: [GestaltungsOption]
        /// Name in der App-Sprache.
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

    /// Zu welcher Gruppe eine Option gehört: Wo steht etwas (Layout, Anordnung), wie sieht der Text aus (Text, Aufzählungszeichen),
    /// was liegt dahinter (Hintergrund).
    static func gruppe(von option: GestaltungsOption) -> String {
        let n = option.name
        if n.hasSuffix("-background") || n.hasSuffix("-background-image") || option.istBildEinstellung { return "hintergrund" }
        if n.hasPrefix("agenda-horizontal") || n == "agenda-direction" { return "anordnung" }
        if n.hasPrefix("agenda-") { return "zeichen" }
        if n.hasSuffix("-align") || n.hasSuffix("-valign") || n.hasSuffix("-gap") { return "layout" }
        if n.hasSuffix("-size") || n.hasSuffix("-weight") || n.hasSuffix("-color") || n.hasSuffix("-font") || n == "nested-lists" { return "text" }
        return "weitere"
    }

    /// Die Optionen eines Bereichs in Gruppen, in der Reihenfolge Layout, Anordnung, Text, Aufzählungszeichen, Hintergrund.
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
    /// Der wirksame Wert einer Gestaltungsoption: der eigene, sofern er zur Auswahl gehört, sonst der Standardwert.
    public func gestaltung(_ name: String) -> String {
        guard let option = GestaltungsSchema.option(name) else { return gestaltungswerte[name] ?? "" }
        if option.festgelegt { return option.standardwert }
        if option.maxZeichen != nil {
            return gestaltungswerte[name].flatMap(option.gueltigesZeichen) ?? option.standardwert
        }
        // Die Zahl der Agenda hatte früher auch 2XL; das ist zu groß für eine Folie, ältere Themes bekommen XL.
        if name == "agenda-number-size", gestaltungswerte[name] == "2xl" { return "xl" }
        if let eigener = gestaltungswerte[name], option.auswahl.contains(where: { $0.wert == eigener }) { return eigener }
        return option.standardwert
    }

    /// Kontrastpaare des Themes: die des Token-Schemas und die, die seine Gestaltung erzeugt – ohne Doppelte.
    /// Geerbte Tokens ohne eigenen Wert werden aufgelöst: Ohne eigene Callout-Fläche steht der Text auf `color-surface`,
    /// und genau dieses Paar wird geprüft und im Befund genannt – nicht viermal dasselbe unter anderem Namen.
    public var kontrastpaare: [Kontrastpaar] {
        var gesehen = Set<String>()
        return (TokenSchema.kontrastpaare + Gestaltung.kontrastpaare(fuer: self) + diagrammPaare)
            .map { Kontrastpaar(vordergrund: wirksamesToken($0.vordergrund), hintergrund: wirksamesToken($0.hintergrund),
                                minimum: $0.minimum, grund: $0.grund) }
            .filter { gesehen.insert("\($0.vordergrund)|\($0.hintergrund)").inserted }
    }

    /// Eigene Reihenfarben der Diagramme (ADR 0045): 3 : 1 gegen den Hintergrund (WCAG 1.4.11), und der Text darauf (Werte in
    /// gestapelten Balken) in der Hintergrundfarbe 4,5 : 1. Geerbte Reihenfarben sind mit Akzent, Text, Info … schon abgedeckt.
    private var diagrammPaare: [Kontrastpaar] {
        (1...6).flatMap { i -> [Kontrastpaar] in
            guard werte["color-chart-\(i)"] != nil else { return [] }
            return [Kontrastpaar(vordergrund: "color-chart-\(i)", hintergrund: "color-background", minimum: 3),
                    Kontrastpaar(vordergrund: "color-background", hintergrund: "color-chart-\(i)", minimum: 4.5)]
        }
    }

    /// Das Token, dessen Wert tatsächlich gilt: das eigene, sonst das, von dem es erbt.
    func wirksamesToken(_ name: String) -> String {
        guard let definition = TokenSchema.token(name), let erbt = definition.erbtVon else { return name }
        if let eigener = werte[name], definition.pruefe(eigener) == nil { return name }
        return wirksamesToken(erbt)
    }
}

extension Theme {
    /// Das Theme für eine Folie: das des Decks mit den Überschreibungen der Folie (ADR 0054).
    public func fuer(_ slide: Slide) -> Theme {
        let format = slide.wirksamesFormat
        guard !format.isEmpty else { return self }
        var neu = self
        for (name, wert) in format { neu.gestaltungswerte[name] = wert }
        return neu
    }
}

/// Übersetzt die Gestaltungsoptionen eines Themes in CSS und Kontrastpaare.
public enum Gestaltung {
    /// CSS der Folien mit Überschreibungen für den Export (ADR 0054): nur die Regeln, die von denen des Themes abweichen, begrenzt
    /// auf die Folie (`data-format`), wie beim Hintergrund. Folien ohne Überschreibung tragen nichts bei.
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

    /// Setzt vor jeden Selektor einer Regel `section[data-format="n"]`; Regeln, die selbst die Folie meinen, bekommen das Attribut.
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

    /// Teilt an Kommas außerhalb von Klammern (`:is(a, b)` bleibt ganz).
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

    /// Farben einer Fläche, auf der eine Vorlage steht.
    struct Flaeche {
        /// Token der Fläche; leer bei einem eigenen Hintergrund.
        let hintergrund: String
        /// CSS-Wert für `background`.
        let css: String
        let text: String
        let ueberschrift: String
        let nebentext: String
        /// Eigene Farbe oder eigener Verlauf des Themes (ADR 0012).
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

        /// Eigener Hintergrund: Schriftfarben wie auf einer Folie automatisch gewählt.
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

        /// Die Fläche einer Vorlage im Theme, z. B. `title` für die Titelfolie. Hintergrundfarbe, Fläche und Akzent
        /// behalten ihre festen Schriftfarben und Kontrastpaare; bei Bild steht der Text auf der Hintergrundfarbe.
        static func von(_ theme: Theme, _ praefix: String) -> Flaeche {
            guard let eigener = theme.eigenerHintergrund("\(praefix)-background") else { return Flaeche("background") }
            if eigener.art == .farbe, let token = Hintergrund.token(in: eigener.farben[0]),
               ["color-background", "color-surface", "color-accent"].contains(token) {
                return Flaeche(String(token.dropFirst(6)))
            }
            return Flaeche(eigener: eigener, theme: theme)
        }

        /// Farben, auf denen der Text steht: der Token-Wert oder die Proben des Verlaufs.
        func grund(_ theme: Theme) -> [Farbe] {
            eigener?.proben(fuer: theme) ?? Farbe(css: theme.wert(hintergrund)).map { [$0] } ?? []
        }
    }

    /// Titelgröße als Stufe; Unbekanntes gilt als `standard`.
    private static func stufe(_ wert: String, standard: Groessenstufe) -> Groessenstufe {
        Groessenstufe(rawValue: wert) ?? standard
    }

    /// Größe von Untertitel oder Dachzeile: beim Standardtitel `lg`, je Stufe des Titels eine Stufe mehr oder weniger,
    /// nie kleiner als die Grundgröße.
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

    /// CSS der Gestaltung; steht im Gerüst nach dem Grundstil und überschreibt ihn.
    public static func css(fuer theme: Theme) -> String {
        let g = theme.gestaltung
        var zeilen = ["/* Gestaltung des Themes (ADR 0009) */"]

        // Titelfolie, Section und Statement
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
        // Auch im Kasten (ADR 0029): Dachzeile und Titel stehen dann in einem <div class="box">.
        zeilen.append(".section > p:first-child, .section > .box > p:first-child { color: var(--\(dachzeileFarbe)); font-family: \(dachzeileSchrift); }")
        zeilen.append(".section > p:first-child, .section > .box > p:first-child { font-size: \(mitwachsendeGroesse(g("section-size"), standard: .xxxl)); }")

        // Hintergrundbild auf Titelfolie, Section und Statement: abgeschwächt mit Schleier in der Fläche der Vorlage,
        // Deckkraft für den schlimmsten Fall berechnet; unverändert (data-image-plain) ohne Schleier (ADR 0029).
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

        // Hintergrundbild auf allen anderen Folien: abgeschwächt mit Schleier über die ganze Folie (ADR 0015, 0029).
        zeilen.append("\(abgeschwaecht):not(:has(> .title-slide, > .section, > .statement))::after { content: \"\"; position: absolute; inset: 0; background: var(--color-background); opacity: \(inhaltsSchleierDeckkraft(fuer: theme)); z-index: 0; pointer-events: none; }")

        // Agenda
        let inhalt = switch g("agenda-numbers") {
        case "leading-zero": #"counter(agenda, decimal-leading-zero) / """#
        case "alpha": #"counter(agenda, upper-alpha) "." / """#
        case "dash": #""–" / """#
        case "custom": agendaFormat(g("agenda-marker"))
        default: #"counter(agenda) "." / """#
        }
        // Die Agenda steht auf ihrem eigenen Hintergrund (Farbe oder Verlauf); die Schriftfarben folgen ihm.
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
        // Senkrecht und waagerecht haben denselben Eintrag, nur die Anordnung der Einträge unterscheidet sich: Die Größenstufe
        // bestimmt den Titel (0,6 davon, fett); der Untertitel ist 0,8 des Titels, die Zahl links davon 3,2-mal so groß wie der
        // Titel – die Ziffer ist nur etwa 0,7 so hoch wie ihre Schrift und reicht dann ungefähr über Titel und Untertitel.
        // So wächst und schrumpft alles gemeinsam, und die Zahl ist immer deutlich größer als der Text.
        let zahlStufe = "var(--size-\(g("agenda-number-size")))"
        let waagerecht = g("agenda-direction") == "horizontal"
        if waagerecht {
            // Waagerecht: Die Einträge stehen nebeneinander, links bündig, mit dem Spaltenabstand (48 px) dazwischen; senkrecht steht der Blockabstand (32 px) zwischen den Einträgen.
            let abstand = "gap: var(--space-gap); font-size: calc(\(zahlStufe) * 0.6);"
            if g("agenda-horizontal-width") == "equal" {
                // Alle so breit wie der längste Eintrag (bricht nicht um, Agenden sind kurz).
                zeilen.append(".agenda { display: grid; grid-auto-flow: column; grid-auto-columns: 1fr; width: max-content; max-width: 100%; \(abstand) }")
            } else {
                // Jeder so breit wie sein Text, überall derselbe Abstand; zu viele brechen in die nächste Zeile um.
                zeilen.append(".agenda { display: flex; flex-direction: row; flex-wrap: wrap; \(abstand) }")
            }
            // Jeder Eintrag steht in einer Zeile und wird nie abgeschnitten. Der Titel ist fett, der Untertitel normal.
            zeilen.append(".agenda > li { align-items: center; white-space: nowrap; font-weight: 700; }")
        } else {
            zeilen.append(".agenda { font-size: calc(\(zahlStufe) * 0.6); gap: var(--space-block); }")
            zeilen.append(".agenda > li { align-items: center; font-weight: 700; }")
        }
        if waagerecht, g("agenda-horizontal-layout") == "top" {
            // Zahl oben: eine Spalte, die Zahl über Titel und Untertitel.
            zeilen.append(".agenda > li { grid-template-columns: minmax(0, 1fr); row-gap: 0.15em; }")
            zeilen.append(".agenda > li::before { grid-row: auto; grid-column: 1; font-size: 2.2em; line-height: 1; }")
            zeilen.append(".agenda > li > p { grid-column: 1; font-size: 0.8em; font-weight: 400; }")
        } else {
            // Zahl links: Titel und Untertitel stehen als Block neben der Zahl, ein Titel allein mittig zu ihr.
            zeilen.append(".agenda > li::before { grid-row: 1; align-self: center; font-size: 3.2em; line-height: 0.75; min-width: 1em; }")
            zeilen.append(".agenda > li:has(> p)::before { grid-row: 1 / span 2; }")
            zeilen.append(".agenda > li > p { font-size: 0.8em; font-weight: 400; }")
        }
        // Ohne Untertitel in der ganzen Liste wird der Titel größer (1,5-mal); die Zahl behält ihre Größe.
        zeilen.append(".agenda:not(:has(> li > p)) { font-size: calc(\(zahlStufe) * 0.9); }")
        let zahlOhneUntertitel = waagerecht && g("agenda-horizontal-layout") == "top" ? "1.5em" : "2.1em"
        zeilen.append(".agenda:not(:has(> li > p)) > li::before { font-size: \(zahlOhneUntertitel); }")

        // Titel + Inhalt: Folientitel oben auf jeder gewöhnlichen Folie
        let titelOben = "section[aria-roledescription] > h2, section[aria-roledescription] > hgroup"
        zeilen.append("\(titelOben) { text-align: \(g("content-title-align") == "center" ? "center" : "left"); }")
        zeilen.append("section[aria-roledescription] > h2, section[aria-roledescription] > hgroup > h2 { font-size: var(\(stufe(g("content-title-size"), standard: .xxl).token)); }")

        // Untertitel: Größe fest (Grundstil), wählbar sind Farbe und Schrift.
        func untertitelFarbe(_ f: Flaeche) -> String {
            switch g("subtitle-color") {
            case "accent": "color-accent"
            case "text": f.text
            default: f.nebentext
            }
        }
        // Untertitel: jeder Absatz in der <hgroup>, vor oder nach dem Titel (ADR 0072).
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
            // Je Ebene eine Stufe der Skala kleiner, nie unter 24 px; Hierarchien bleiben gleich groß.
            zeilen.append("li > ul, li > ol { font-size: max(24px, calc(1em / var(--size-scale))); }")
            zeilen.append(".hierarchy ul, .hierarchy ol { font-size: inherit; }")
        }

        // Zwei Spalten
        let abstand = switch g("split-gap") {
        case "narrow": "calc(var(--space-gap) * 0.5)"
        case "wide": "calc(var(--space-gap) * 1.5)"
        default: "var(--space-gap)"
        }
        let spalten = Klassen.spaltenSelektor
        zeilen.append("\(spalten) { gap: \(abstand); }")

        // Callout-Stil Rahmen (ADR 0025): feine Linie rundum in der Variantenfarbe statt des Streifens, in der Rahmenstärke der Kästen;
        // „Ohne“: weder Streifen noch Rahmen, die getönte Fläche und das Symbol zeigen die Art.
        let calloutStil = CalloutStil(rawValue: theme.wert("callout-style")) ?? .streifen
        if calloutStil != .streifen {
            for v in CalloutVariante.allCases.map(\.rawValue) {
                zeilen.append(calloutStil == .rahmen
                    ? ".callout-\(v) { box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-\(v)); border: var(--border-width) solid var(--color-\(v)); }"
                    : ".callout-\(v) { box-shadow: none; }")
            }
        }

        zeilen += tabellenCSS(theme)

        // Diagramme: Form der Hilfslinien; die Enden folgen dem Radius der Kästen (null = eckig, sonst rund; ADR 0043).
        let rund = FolienGeruest.radius(in: theme) > 0
        let enden = rund ? "round" : "butt"
        // Gedeckelt: Eine dicke Linienstärke des Themes ließe die Hilfslinien die Beschriftung der Achsen erdrücken.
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
            // Punkte: bei runden Enden ein Strich der Länge null, dessen Kappe den Punkt zeichnet.
            zeilen.append(rund
                ? ".chart .gitter { stroke-dasharray: 0 calc(\(breite) * 4); stroke-linecap: round; }"
                : ".chart .gitter { stroke-dasharray: \(breite) calc(\(breite) * 3); stroke-linecap: butt; }")
        }

        return zeilen.map { "  " + $0 }.joined(separator: "\n")
    }

    /// Deckkraft des Schleiers in der Flächenfarbe: gerade so stark, dass Text, Nebentext und Überschrift
    /// (und bei Bedarf die Akzentfarbe) auch dann ihren Mindestkontrast halten, wenn das Bild an dieser Stelle
    /// reines Weiß oder reines Schwarz ist. Gemischt wird wie im Browser in sRGB.
    public static func schleierDeckkraft(fuer theme: Theme, flaeche: String) -> String {
        let g = theme.gestaltung
        let akzent = (g("section-kicker-color") == "accent" && Flaeche.von(theme, "section").hintergrund == "color-\(flaeche)")
            || (g("subtitle-color") == "accent" && Flaeche.von(theme, "title").hintergrund == "color-\(flaeche)")
        return schleierDeckkraft(fuer: theme, flaeche: flaeche, mitAkzent: akzent)
    }

    static func schleierDeckkraft(fuer theme: Theme, flaeche wahl: String, mitAkzent: Bool) -> String {
        schleierDeckkraft(fuer: theme, flaeche: Flaeche(wahl), mitAkzent: mitAkzent)
    }

    /// Bei einem eigenen Verlauf zählt jede Stelle: Die Deckkraft reicht für die schwächste.
    static func schleierDeckkraft(fuer theme: Theme, flaeche f: Flaeche, mitAkzent: Bool) -> String {
        var anforderungen: [(String, Double)] = [(f.text, 4.5), (f.nebentext, 4.5), (f.ueberschrift, 3)]
        if mitAkzent { anforderungen.append(("color-accent", 4.5)) }
        return deckkraft(theme, gruende: f.grund(theme), anforderungen: anforderungen)
    }

    /// Schleier über die ganze Folie in der Hintergrundfarbe: Text, Nebentext, Links 4,5 : 1, Überschriften und Linien 3 : 1,
    /// die Akzentfarbe 4,5 : 1, wo die Gestaltung sie als Textfarbe auf der Folie nutzt (ADR 0015).
    public static func inhaltsSchleierDeckkraft(fuer theme: Theme) -> String {
        var anforderungen: [(String, Double)] = [("color-text", 4.5), ("color-text-muted", 4.5), ("color-link", 4.5),
                                                  ("color-heading", 3), ("color-border", 3)]
        if theme.gestaltung("agenda-number-color") == "accent" {
            anforderungen.append(("color-accent", 4.5))
        }
        return deckkraft(theme, gruende: Farbe(css: theme.wert("color-background")).map { [$0] } ?? [], anforderungen: anforderungen)
    }

    /// Kleinste Deckkraft, bei der alle Anforderungen über reinem Weiß und reinem Schwarz halten.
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
        // Kleinste Deckkraft in Hundertsteln, dazu etwas Reserve für Rundung und Bildkanten.
        guard let minimal = (0...100).first(where: { reicht(Double($0) / 100) }) else { return "1" }
        let wert = min(100, minimal + 3)
        return wert == 100 ? "1" : String(format: "%.2f", Double(wert) / 100)
    }

    /// Farbpaare, die erst durch die Gestaltung entstehen; jedes nennt die Option, die es verursacht.
    /// `content`-Wert der Aufzählungszeichen einer Agenda mit eigenem Format: `{n}` ist die Zahl, alles andere steht, wie es ist.
    /// Ohne `{n}` ein festes Zeichen. Das Format ist geprüft (keine Anführungszeichen, Backslashes oder Klammern).
    static func agendaFormat(_ format: String) -> String {
        guard let platzhalter = format.range(of: "{n}") else { return "\"\(format)\" / \"\"" }
        let davor = String(format[..<platzhalter.lowerBound]), danach = String(format[platzhalter.upperBound...])
        return (davor.isEmpty ? "" : "\"\(davor)\" ") + "counter(agenda)" + (danach.isEmpty ? "" : " \"\(danach)\"") + " / \"\""
    }

    /// Linien der Tabellen (ADR 0062): Kopfzeile und Zeilenkopf dick in Überschriftenfarbe, alle anderen dünn in der Rasterfarbe.
    /// Die Matrix besteht aus einzelnen Kästen: Ihre Köpfe sind nur Beschriftung (ADR 0062).
    private static func tabellenCSS(_ theme: Theme) -> [String] {
        let alleDick = theme.wert("table-lines-weight") == TabellenLinienstaerke.alle.wert
        let dick = "max(var(--border-width), var(--line-width))"
        let duenn = alleDick ? dick : "1px"
        let t = "table:not(.matrix)"
        let kopf = "var(--color-heading)"
        var z = ["/* Tabellen: Linien \(alleDick ? "alle dick" : "Kopf dick") */",
                 "\(t) { border: 0; }",
                 "\(t) :is(th, td) { border-bottom: \(duenn) solid var(--color-chart-grid); }"]
        z += ["\(t) > :is(tbody, tfoot):last-of-type > tr:last-child > :is(th, td) { border-bottom: 0; }",
              "\(t) th { background: none; color: \(kopf); }",
              "\(t) th[scope=\"col\"] { border-bottom: \(dick) solid \(kopf); }",
              "\(t) th[scope=\"row\"] { border-right: \(dick) solid \(kopf); }",
              // Die Linie des Zeilenkopfs läuft durch die Kopfzeile: Die erste Kopfzelle trägt sie mit.
              "\(t):has(th[scope=\"row\"]) tr:has(> th[scope=\"col\"]) > th[scope=\"col\"]:first-child { border-right: \(dick) solid \(kopf); }",
              // Die leere Zelle oben links gehört zu beiden Köpfen: Sie trägt die Linien von Kopfzeile und Zeilenkopf.
              "\(t) tr:has(> th[scope=\"col\"]) > td:empty:first-child { border-bottom: \(dick) solid \(kopf); border-right: \(dick) solid \(kopf); }",
              ".matrix th { background: none; color: \(kopf); border: 0; border-radius: 0; }"]
        return z
    }

    static func kontrastpaare(fuer theme: Theme) -> [Kontrastpaar] {
        let g = theme.gestaltung
        var paare: [Kontrastpaar] = []
        for (praefix, bereich) in [("title", "Titelfolie"), ("section", "Section"), ("statement", "Statement"), ("agenda", "Agenda")] {
            let f = Flaeche.von(theme, praefix)
            // Eigene Hintergründe prüft `Theme.hintergrundProbleme` an jeder Stelle.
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
    /// Folie für die Vorschau eines Bereichs im Theme-Editor.
    /// Beispielbild für die Vorschau von Kasten und Schleier: bunter Verlauf als eingebettetes SVG, kein Medium.
    static let beispielbild = "data:image/svg+xml;charset=utf-8,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 9' preserveAspectRatio='none'%3E%3Cdefs%3E%3ClinearGradient id='g' x1='0' y1='0' x2='1' y2='1'%3E%3Cstop offset='0' stop-color='%23f9d36b'/%3E%3Cstop offset='0.5' stop-color='%2329c7ac'/%3E%3Cstop offset='1' stop-color='%23142a66'/%3E%3C/linearGradient%3E%3C/defs%3E%3Crect width='16' height='9' fill='url(%23g)'/%3E%3Ccircle cx='12' cy='3' r='2.5' fill='%23ffffff' fill-opacity='0.8'/%3E%3C/svg%3E"

    /// Dasselbe Beispielbild für Vorschauen in der App, z. B. in der Element-Galerie.
    public static var beispielbildURL: String { beispielbild }

    public static func musterfolie(fuer bereich: String, mitHintergrundbild: Bool) -> Slide {
        let slide = musterfolie(fuer: bereich)
        guard mitHintergrundbild else { return slide }
        return Slide(id: slide.id, html: slide.html, hintergrund: .bild(beispielbild))
    }

    /// - Parameter agendaGleichBreit: Bei der Agenda mit „Gleich breit“ ähnlich lange Einträge, sonst deutlich verschieden lange –
    ///   so sieht man in der Vorschau den Unterschied der beiden Breiten. `agendaMitUntertitel`: ohne Untertitel nur die Titel.
    public static func musterfolie(fuer bereich: String, agendaGleichBreit: Bool = false, agendaMitUntertitel: Bool = true) -> Slide {
        // Texte in der App-Sprache: Die Vorschau gehört zur Oberfläche, nicht zu einem Deck.
        func w(_ text: String) -> String { Lokalisierung.anzeige(text) }
        // Agenda: „Gleich breit“ mit ähnlich langen, „Nach Inhalt“ mit deutlich verschieden langen Einträgen (Titel, Untertitel).
        func agendaHTML() -> String {
            let punkte: [(String, String?)] = agendaGleichBreit
                ? [("Async/Await", "Ohne Callbacks"), ("Task Groups", "Strukturiert"), ("Fehlerfälle", "Sauber beenden"), ("Diskussion", "Offene Punkte")]
                : [("Async/Await", "Ohne Callbacks"), ("Tasks", "Parallel"), ("Fehlerbehandlung", "Sicher scheitern"), ("Fragen", nil)]
            let liste = punkte.map { titel, untertitel in
                "<li>\(w(titel))" + (agendaMitUntertitel ? untertitel.map { "<p>\(w($0))</p>" } ?? "" : "") + "</li>"
            }.joined()
            return "<h2>\(w("Agenda"))</h2><ol>\(liste)</ol>"
        }
        // Inhalt wie aus einem Entwickler-Vortrag, passend zu den Musterfolien der Token-Gruppen.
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
