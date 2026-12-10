import Foundation

/// Hintergrund einer Folie: eine eigene Eigenschaft außerhalb ihres HTML (ADR 0012).
/// Farben sind frei; die Schriftfarben wählt die App und prüft den Kontrast an jeder Stelle.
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
    /// Farben: eine bei Farbe, zwei bei Verlauf. Jede ist eine eigene Farbe (`#rrggbb`) oder eine Theme-Farbe
    /// als Verweis auf den Token (`var(--color-accent)`), die mit dem Theme mitzieht.
    public var farben: [String]
    public var richtung: Richtung
    /// Name des Mediums bei Bild.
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

/// Welche Schriftfarben auf einem eigenen Hintergrund gelten.
public enum Schriftfarben: String, Sendable {
    /// Text, Nebentext, Überschrift und Link wie im Theme.
    case theme
    /// Durchgehend die Schriftfarbe auf Akzent (`--color-on-accent`).
    case aufAkzent
}

// MARK: - Kontrast

extension Hintergrund {
    /// Wie viele Proben ein Verlauf über die ganze Fläche bekommt.
    static let probenProVerlauf = 51

    /// Token-Name eines Verweises wie `var(--color-accent)`; `nil` bei eigener Farbe.
    static func token(in wert: String) -> String? {
        guard wert.hasPrefix("var(--"), wert.hasSuffix(")") else { return nil }
        let name = String(wert.dropFirst(6).dropLast())
        return TokenSchema.token(name)?.art == .farbe ? name : nil
    }

    /// Ist der Wert eine deckende Farbe oder ein Verweis auf ein Farb-Token?
    static func istGueltig(_ wert: String) -> Bool {
        token(in: wert) != nil || Farbe(css: wert) != nil
    }

    /// Der Farbwert, mit Verweisen im Theme aufgelöst.
    public static func farbe(_ wert: String, theme: Theme) -> Farbe? {
        token(in: wert).map { Farbe(css: theme.wert($0)) } ?? Farbe(css: wert)
    }

    private var anzahlOk: Bool { farben.count == (art == .verlauf ? 2 : 1) }

    /// Farben an dicht verteilten Stellen der Fläche, gemischt in sRGB wie im Browser.
    /// Leer bei Bild oder ungültigen Farben.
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

    /// Hat die Fläche nur gültige Farben? Ein Bild zählt nicht als Farbe.
    public var hatGueltigeFarben: Bool { art == .bild || (anzahlOk && farben.allSatisfy(Self.istGueltig)) }

    /// Anforderungen je Schriftfarbengruppe: Token und Mindestkontrast.
    private static func anforderungen(_ schrift: Schriftfarben) -> [(String, Double)] {
        switch schrift {
        case .theme: [("color-text", 4.5), ("color-text-muted", 4.5), ("color-link", 4.5), ("color-heading", 3)]
        case .aufAkzent: [("color-on-accent", 4.5)]
        }
    }

    /// Wie gut eine Gruppe die Anforderungen erfüllt (≥ 1 reicht) und der kleinste Kontrast des Fließtexts.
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

    /// Die Schriftfarben mit dem besseren Kontrast; `nil`, wenn keine Gruppe überall reicht (oder bei Bild).
    public func schriftfarben(fuer theme: Theme) -> Schriftfarben? {
        guard let beste = besteGruppe(theme), beste.erfuellung >= 1 else { return nil }
        return beste.schrift
    }

    /// Die Schriftfarbengruppe mit dem besseren Kontrast – auch wenn sie nicht überall reicht.
    func besteSchriftfarben(fuer theme: Theme) -> Schriftfarben? {
        besteGruppe(theme)?.schrift
    }

    /// Kleinster Kontrast des Fließtexts mit der besseren Schriftfarbengruppe – auch wenn er nicht reicht.
    public func kontrast(fuer theme: Theme) -> Double? {
        besteGruppe(theme)?.kontrast
    }

    /// Reicht die Akzentfarbe als Textfarbe überall auf dem Hintergrund?
    func akzentReicht(_ theme: Theme) -> Bool {
        guard let akzent = Farbe(css: theme.wert("color-accent")) else { return false }
        return proben(fuer: theme).allSatisfy { akzent.kontrast(zu: $0) >= 4.5 }
    }
}

// MARK: - CSS und HTML

extension Hintergrund {
    /// CSS-Wert für `background`; `nil` bei Bild oder ungültigen Farben.
    public var cssWert: String? { cssWert(farben) }

    /// CSS-Wert mit aufgelösten Verweisen – für die Folie, die Schrift-Tokens umdefiniert.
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

    /// Quelle des Bildes: Verweis ins Deck, oder ein eingebettetes Beispielbild (`data:`) für Vorschauen.
    var bildQuelle: String? {
        guard art == .bild, let medium, !medium.isEmpty else { return nil }
        return medium.hasPrefix("data:") ? medium : Deck.verweis(aufMedium: medium)
    }

    /// Das dekorative `<img>` des Hintergrundbildes, wie es das Gerüst einsetzt.
    public var bildHTML: String? {
        bildQuelle.map { quelle in
            let klasse = darstellung == .einpassen ? "background contain" : "background"
            return #"<img class="\#(klasse)" src="\#(FolienGeruest.maskiert(quelle))" alt="">"#
        }
    }

    /// Attribute der `<section>`, über die das CSS die Folie anspricht: `data-background` für eigenes CSS der Folie,
    /// `data-image-plain` für ein Hintergrundbild ohne Schleier (ADR 0029).
    /// `data-format` für Folien mit Überschreibungen der Gestaltung (ADR 0054); begrenzt deren Regeln im Export auf die Folie.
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

    /// CSS für Farbe, Verlauf und Textfarbe auf Bild aller Folien eines Decks.
    public static func css(fuer deck: Deck) -> String {
        deck.slides.enumerated()
            .map { css(fuer: $1, nummer: $0 + 1, in: deck) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    /// CSS einer Folie: Farbe und Verlauf, oder bei unverändertem Bild die Textfarbe auf dem Bild (ADR 0029).
    static func css(fuer slide: Slide, nummer: Int, in deck: Deck) -> String {
        let theme = deck.theme
        if let farbe = deck.textfarbeAufBild(fuer: slide) {
            let p = #"section[data-background="\#(nummer)"]"#
            let textTokens = ["color-text", "color-text-muted", "color-heading", "color-link", "color-border"]
            let original = textTokens.map { "--\($0): \(theme.wert($0));" }.joined(separator: " ")
            return [
                "\(p) { \(textTokens.map { "--\($0): \(farbe);" }.joined(separator: " ")) }",
                // Titel, Untertitel und Dachzeile in dieser einen Farbe; Kästen behalten ihre Farben.
                "\(p) :is(.title-slide, .section, .statement) :is(h2, p):not(.box *) { color: \(farbe); }",
                "\(p) :is(.box, \(Klassen.kastenListenSelektor) > li, .hierarchy .node, .matrix td, pre, th, :not(pre) > code, :is(.callout-info, .callout-success, .callout-warning, .callout-error)) { \(original) }",
            ].joined(separator: "\n")
        }
        guard let h = slide.hintergrund, let wert = h.cssWert(aufgeloest: theme) else { return "" }
        let p = #"section[data-background="\#(nummer)"]"#
        let schrift = h.schriftfarben(fuer: theme) ?? .theme
        var zeilen: [String] = []
        // Auch Rahmen und Pfeile wechseln mit, sonst stünden sie dunkel auf dunklem Grund.
        let textTokens = ["color-text", "color-text-muted", "color-heading", "color-link", "color-border"]
        if schrift == .aufAkzent {
            let auf = theme.wert("color-on-accent")
            zeilen.append("\(p) { background: \(wert); \(textTokens.map { "--\($0): \(auf);" }.joined(separator: " ")) }")
            // Flächen auf der Folie behalten ihre geprüften Theme-Farben.
            let original = textTokens.map { "--\($0): \(theme.wert($0));" }.joined(separator: " ")
            zeilen.append("\(p) :is(.box, \(Klassen.kastenListenSelektor) > li, .hierarchy .node, .matrix td, pre, th, :not(pre) > code, :is(.callout-info, .callout-success, .callout-warning, .callout-error)) { \(original) }")
            zeilen.append("\(p) :is(th, :not(pre) > code) { color: var(--color-text); }")
        } else {
            zeilen.append("\(p) { background: \(wert); }")
        }

        // Titelfolie, Section und Statement werden durchsichtig und nehmen die gewählten Schriftfarben.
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

    /// Übernimmt ein `<img class="background">` aus dem HTML älterer Decks als Eigenschaft und entfernt es.
    static func uebernimm(aus html: String) -> (html: String, hintergrund: Hintergrund?) {
        let bilder = HTMLFragment(html).elemente("img")
            .filter { ($0.attribut("class") ?? "").split(separator: " ").contains("background") }
        guard let erstes = bilder.first else { return (html, nil) }
        let ohne = html.replacing(/<img\b[^>]*\bclass="[^"]*\bbackground\b[^"]*"[^>]*>\n?/, with: "")
        let medium = erstes.attribut("src").flatMap(Verweispruefung.mediumName(aus:))
        return (ohne, medium.map { .bild($0) })
    }
}

// MARK: - Folie und Deck

extension Slide {
    /// Name des Mediums, das als Hintergrundbild gesetzt ist.
    public var hintergrundMedium: String? {
        hintergrund?.art == .bild ? hintergrund?.medium : nil
    }
}

extension Deck {
    /// Setzt oder entfernt (`nil`) den Hintergrund einer Folie. Das HTML bleibt unberührt.
    public mutating func setzeHintergrund(_ hintergrund: Hintergrund?, fuer id: Slide.ID) {
        guard let index = slides.firstIndex(where: { $0.id == id }) else { return }
        slides[index].hintergrund = hintergrund
    }
}

// MARK: - Vorschläge

/// Eine Theme-Farbe als Vorschlag für Farbe und Verlauf.
public struct Farbvorschlag: Equatable, Hashable, Sendable {
    public let name: String
    /// Gespeicherter Wert: Verweis auf den Token, z. B. `var(--color-accent)`.
    public let wert: String
    /// Aufgelöster Wert im Theme, zum Anzeigen.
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

    /// Die Farben des Themes als Vorschläge; gleiche Werte nur einmal, mit zusammengefassten Namen.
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

    /// Lesbarer Name eines Farbwerts: der Name der Theme-Farbe oder der Hex-Wert.
    public static func name(von wert: String, theme: Theme) -> String {
        guard let token = token(in: wert) else { return wert }
        return vorschlagsTokens.first { $0.1 == token }.map { Lokalisierung.anzeige($0.0) } ?? token
    }

    /// Platzhalterbild für die Bearbeitung: grau mit Bildsymbol, nie in Präsentation oder Export.
    static let platzhalterbild = "data:image/svg+xml;charset=utf-8,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 160 90' preserveAspectRatio='xMidYMid slice'%3E%3Crect width='160' height='90' fill='%23d9dce1'/%3E%3Cg fill='none' stroke='%239aa0a9' stroke-width='2.5' stroke-linejoin='round'%3E%3Crect x='62' y='30' width='36' height='30' rx='3'/%3E%3Cpath d='M62 54l10-10 8 8 6-6 12 12'/%3E%3C/g%3E%3Ccircle cx='89' cy='38' r='3' fill='%239aa0a9'/%3E%3C/svg%3E"

    static var platzhalterHTML: String {
        #"<img class="background placeholder" src="\#(platzhalterbild)" alt="">"#
    }
}

// MARK: - Theme

/// Ein Kontrastproblem eines eigenen Hintergrunds im Theme.
public struct HintergrundProblem: Equatable, Sendable {
    /// Bereich im Theme-Editor, z. B. „Titelfolie“.
    public let bereich: String
    public let meldung: String
}

extension Theme {
    static let vorlagenHintergruende = [("title", "Titelfolie", "title-slide"), ("section", "Section", "section"),
                                        ("statement", "Statement", "statement"), ("agenda", "Agenda", "agenda")]

    /// Frühere Auswahlen, die heute als Farbe mit dem entsprechenden Token gelten.
    private static let fruehereFarben: Set<String> = ["background", "surface", "accent"]

    /// Theme-Farbe, die eine Vorlage ohne eigene Angabe hat.
    private static let standardFarben = ["title-background": "color-background", "section-background": "color-accent",
                                         "statement-background": "color-background", "agenda-background": "color-background"]

    /// Gewählte Füllung einer Vorlage: `color`, `gradient` oder `image`; frühere Werte gelten als `color`.
    public func hintergrundWahl(_ option: String) -> String {
        if let roh = gestaltungswerte[option], Self.fruehereFarben.contains(roh) { return "color" }
        // Ein Bild im Theme gibt es nur für Titelfolie und Section; frühere Wahlen bei Statement und Agenda gelten als Farbe.
        if ["statement-background", "agenda-background"].contains(option), gestaltung(option) == "image" { return "color" }
        return gestaltung(option)
    }

    /// Farbe oder Verlauf einer Vorlage; `nil` bei Bild.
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

    /// Kontrastprobleme der Farben und Verläufe, die nicht schon als Token-Paar geprüft werden (Regel „Kontrast im Theme“).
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
                // Bei einem Verlauf kein Wert: Die App sieht nur Stichproben, nicht jede Stelle.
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

    /// Option der Vorlage, auf der die Folie steht: `title-background`, `section-background`, `statement-background`
    /// oder bei gewöhnlichen Folien `split-` (Folien mit `columns`), `agenda-` bzw. `content-background-image` (ADR 0015).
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

    /// Bereich, dessen Bild des Themes eine Folie ohne eigenen Hintergrund zeigt – sofern das Theme dort „Bild“
    /// gewählt und ein Bild hinterlegt hat (ADR 0028).
    public func themeBild(fuer slide: Slide) -> String? {
        let option = hintergrundOption(fuer: slide).option
        return hintergrundWahl(option) == "image" && bilder[option] != nil ? option : nil
    }

    /// Präfix der Bild-Einstellungen eines Bereichs, z. B. `title` oder `content` (ADR 0029).
    func bildPraefix(fuer slide: Slide) -> String {
        let option = hintergrundOption(fuer: slide).option
        return String(option.prefix { $0 != "-" })
    }

    /// Ob über dem Hintergrundbild der Schleier liegt: Wahl der Folie, sonst des Themes (ADR 0029).
    public func bildAbgeschwaecht(fuer slide: Slide) -> Bool {
        slide.bildAbschwaechen ?? (gestaltung("\(bildPraefix(fuer: slide))-image-soften") != "off")
    }

    /// Textfarbe auf unverändertem Bild: Wahl der Folie, sonst des Themes.
    public func bildTextfarbe(fuer slide: Slide) -> BildTextfarbe {
        slide.bildTextfarbe ?? BildTextfarbe(rawValue: gestaltung("\(bildPraefix(fuer: slide))-image-color")) ?? .automatisch
    }

    /// Die hellere und die dunklere von Text- und Hintergrundfarbe.
    public var hellUndDunkel: (hell: String, dunkel: String) {
        let (a, b) = (wert("color-text"), wert("color-background"))
        let la = Farbe(css: a)?.leuchtdichte ?? 0, lb = Farbe(css: b)?.leuchtdichte ?? 1
        return la >= lb ? (a, b) : (b, a)
    }

    /// Sieht das Theme für die Vorlage dieser Folie ein Hintergrundbild vor?
    public func siehtBildVor(fuer slide: Slide) -> Bool {
        hintergrundWahl(hintergrundOption(fuer: slide).option) == "image"
    }

    /// Was das Theme als Hintergrund für diese Folie festlegt, z. B. „Titelfolie: Verlauf“.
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

// MARK: - Text auf Hintergrundbild (ADR 0029)

extension Deck {
    /// Das Hintergrundbild einer Folie: ihr eigenes oder – ohne eigenen Hintergrund – das des Themes.
    public func bilddaten(fuer slide: Slide) -> Data? {
        if let h = slide.hintergrund {
            guard h.art == .bild, let medium = h.medium else { return nil }
            return medien[medium]
        }
        return theme.themeBild(fuer: slide).flatMap { theme.bilder[$0] }
    }

    /// Bereich, in dem der Text steht (Anteile, y von oben): aus Ausrichtung und Lage der Vorlage; bei Inhaltsfolien
    /// das ganze Bild. Großzügig bemessen.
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

    /// Raster des Bildes und der Teil davon, der auf der Folie im Textbereich zu sehen ist (Anteile 0…1 im Bild).
    /// Geprüft wird, was auf der Folie zu sehen ist: Bei „Füllen“ zeigt die Folie nur einen mittleren Ausschnitt.
    private func bildImTextbereich(fuer slide: Slide) -> (raster: BildRaster, x0: Double, y0: Double, x1: Double, y1: Double)? {
        guard let daten = bilddaten(fuer: slide), let raster = BildAnalyse.raster(daten) else { return nil }
        let b = textbereich(fuer: slide)
        let einpassen = slide.hintergrund?.darstellung == .einpassen
        let bild = Double(raster.breite) / Double(raster.hoehe)
        let folie = Double(FolienGeruest.breite) / Double(FolienGeruest.hoehe)
        // Folienkoordinate → Bildkoordinate je Achse: Anteil, den das Bild auf der Folie einnimmt bzw. zeigt.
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

    /// Schlechtester Kontrast einer Farbe gegen das Bild im Textbereich; `nil` ohne lesbares Bild.
    public func kontrastAufBild(fuer slide: Slide, farbe: String) -> Double? {
        guard let f = Farbe(css: farbe), let a = bildImTextbereich(fuer: slide) else { return nil }
        return a.raster.schlechtesterKontrast(f, x0: a.x0, y0: a.y0, x1: a.x1, y1: a.y1)
    }

    /// Anteil des Textbereichs, auf dem eine Farbe mindestens 4,5 : 1 erreicht; `nil` ohne lesbares Bild.
    func lesbarerAnteilAufBild(fuer slide: Slide, farbe: String) -> Double? {
        guard let f = Farbe(css: farbe), let a = bildImTextbereich(fuer: slide) else { return nil }
        return a.raster.lesbarerAnteil(f, x0: a.x0, y0: a.y0, x1: a.x1, y1: a.y1)
    }

    /// Textfarbe auf unverändertem Bild; `nil`, wenn die Folie kein Bild hat oder es abgeschwächt ist.
    public func textfarbeAufBild(fuer slide: Slide) -> String? {
        guard bilddaten(fuer: slide) != nil, !theme.bildAbgeschwaecht(fuer: slide) else { return nil }
        let (hell, dunkel) = theme.hellUndDunkel
        switch theme.bildTextfarbe(fuer: slide) {
        case .hell: return hell
        case .dunkel: return dunkel
        case .automatisch:
            // Die Farbe, die auf dem größeren Teil des Bildes lesbar ist. Bei gleichem Anteil (z. B. ruhiges Bild, auf dem
            // beide ganz oder gar nicht reichen) entscheidet der schlechteste Punkt.
            let a = (hell: lesbarerAnteilAufBild(fuer: slide, farbe: hell) ?? 0, dunkel: lesbarerAnteilAufBild(fuer: slide, farbe: dunkel) ?? 0)
            if abs(a.hell - a.dunkel) > 0.005 { return a.hell > a.dunkel ? hell : dunkel }
            let k = (hell: kontrastAufBild(fuer: slide, farbe: hell) ?? 0, dunkel: kontrastAufBild(fuer: slide, farbe: dunkel) ?? 0)
            return k.hell > k.dunkel ? hell : dunkel
        }
    }
}

