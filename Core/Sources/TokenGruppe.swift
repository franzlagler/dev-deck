import Foundation

/// Group of Tokens in the Theme editor. Each group has its own sample slides that show only what concerns it –
/// so the preview stays large enough, and new elements go on the slide of their group (or on another one).
public enum TokenGruppe: String, CaseIterable, Sendable {
    case farben, schrift, groessen, abstaende, kaesten, diagramme, code

    public var name: String {
        let name = switch self {
        case .farben: "Farben"
        case .schrift: "Schrift"
        case .groessen: "Größen"
        case .abstaende: "Abstände"
        case .kaesten: "Kästen"
        case .diagramme: "Diagramme und Tabellen"
        case .code: "Code"
        }
        return Lokalisierung.anzeige(name)
    }

    /// Sections in the Theme editor: usually one; for the boxes the callouts get a section of their own with
    /// one shared explanation instead of eight nearly identical descriptions, for the diagrams the tables.
    public var abschnitte: [TokenAbschnitt] {
        if self == .schrift {
            // Fonts, then everything about the headings together, then the text.
            func abschnitt(_ titel: String, _ namen: [String]) -> TokenAbschnitt {
                TokenAbschnitt(titel: Lokalisierung.anzeige(titel), tokens: tokens.filter { namen.contains($0.name) }, fussnote: nil)
            }
            return [abschnitt("Schriften", ["font-body", "font-heading", "font-code"]),
                    abschnitt("Überschriften", ["font-weight-heading", "letter-spacing-heading", "line-height-heading"]),
                    abschnitt("Text", ["line-height-text"])]
        }
        if self == .diagramme {
            let istTabelle: (TokenDefinition) -> Bool = { $0.name.hasPrefix("table-") }
            return [TokenAbschnitt(titel: nil, tokens: tokens.filter { !istTabelle($0) }, fussnote: nil),
                    TokenAbschnitt(titel: Lokalisierung.anzeige("Tabellen"), tokens: tokens.filter(istTabelle), fussnote: nil)]
        }
        guard self == .kaesten else { return [TokenAbschnitt(titel: nil, tokens: tokens, fussnote: nil)] }
        let istCallout: (TokenDefinition) -> Bool = { t in
            t.name == "callout-style" || CalloutVariante.allCases.contains { t.name.hasPrefix("color-\($0.rawValue)") }
        }
        return [TokenAbschnitt(titel: nil, tokens: tokens.filter { !istCallout($0) }, fussnote: nil),
                TokenAbschnitt(titel: Lokalisierung.anzeige("Callouts"), tokens: tokens.filter(istCallout),
                               fussnote: Lokalisierung.anzeige("Farbe: Streifen oder Rahmen und Symbol. Fläche: getönter Hintergrund."))]
    }

    /// The group's Tokens in schema order.
    public var tokens: [TokenDefinition] { TokenSchema.tokens.filter { $0.gruppe == self } }

    /// Wrapper of the sample slides: content centered, columns do not stretch to full height.
    static let zentriert = #"<div style="height: 100%; display: flex; flex-direction: column; justify-content: center">"#

    /// Sample slides for a Theme: for the sizes they depend on the values (one slide if all steps fit at real size,
    /// otherwise two); otherwise they are the general ones.
    public func musterfolien(fuer theme: Theme) -> [Slide] {
        switch self {
        case .groessen: Self.groessenFolien(fuer: theme)
        case .abstaende: []   // The spacings are shown by `abstandsSchemas(fuer:)`.
        default: musterfolien
        }
    }

    // MARK: Spacing schemas

    /// Three schemas for the spacings, drawn like those of the class reference (ADR 0051): gray surfaces for title and text, the spacing in
    /// the accent color, the content area dashed. The measurements are in true proportion to the slide: a 96 px margin is 96 of 1920 px.
    /// The app places the numbers above them; they are in `masse` as fractions of the slide.
    public func abstandsSchemas(fuer theme: Theme) -> [AbstandsSchema] {
        guard self == .abstaende else { return [] }
        typealias F = KlassenSchema.Flaeche
        func w(_ text: String) -> String { Lokalisierung.anzeige(text) }
        func px(_ token: String) -> Double { Self.px(theme, token) }
        func zahl(_ token: String) -> String { "\(Int(px(token).rounded()))" }
        func fx(_ wert: Double) -> Double { wert / Double(FolienGeruest.breite) }
        func fy(_ wert: Double) -> Double { wert / Double(FolienGeruest.hoehe) }
        let rx = fx(px("space-slide")), ry = fy(px("space-slide"))

        // Only dimension lines with end ticks and the number, no surfaces. The lines have the real length in proportion to the slide.
        func waagrecht(_ x: Double, _ y: Double, _ laenge: Double) -> [F] {
            [F(x: x, y: y, breite: laenge, hoehe: 0, art: .strich, form: .linie),
             F(x: x, y: y - 0.016, breite: 0, hoehe: 0.032, art: .strich, form: .linie),
             F(x: x + laenge, y: y - 0.016, breite: 0, hoehe: 0.032, art: .strich, form: .linie)]
        }
        func senkrecht(_ x: Double, _ y: Double, _ laenge: Double) -> [F] {
            [F(x: x, y: y, breite: 0, hoehe: laenge, art: .strich, form: .linie),
             F(x: x - 0.01, y: y, breite: 0.02, hoehe: 0, art: .strich, form: .linie),
             F(x: x - 0.01, y: y + laenge, breite: 0.02, hoehe: 0, art: .strich, form: .linie)]
        }

        func zeilen(x: Double, y: Double, breite: Double, abstand: Double = 0.034, hoehe: Double = 0.02) -> [F] {
            [1.0, 0.96, 0.55].enumerated().map { i, anteil in
                F(x: x, y: y + Double(i) * abstand, breite: breite * anteil, hoehe: hoehe, art: .inhalt)
            }
        }

        // Slide margin: the content area as an empty box, a dimension line to it at every edge. It starts a bit before the
        // slide edge and ends just before the box so that it sticks nowhere.
        let abstandX = 0.008, abstandY = 0.014, luftX = 0.008, luftY = 0.014
        let rand = AbstandsSchema(
            titel: "\(w("Folienrand")) \(zahl("space-slide")) px",
            schema: KlassenSchema(flaechen: [
                F(x: rx, y: ry, breite: 1 - 2 * rx, hoehe: 1 - 2 * ry, art: .kasten),
            ] + waagrecht(abstandX, 0.5, rx - abstandX - luftX) + waagrecht(1 - rx + luftX, 0.5, rx - abstandX - luftX)
              + senkrecht(0.5, abstandY, ry - abstandY - luftY) + senkrecht(0.5, 1 - ry + luftY, ry - abstandY - luftY)),
            masse: [
                .init(text: zahl("space-slide"), x: (abstandX + rx - luftX) / 2, y: 0.5 - 0.07, aufAkzent: false),
                .init(text: zahl("space-slide"), x: 1 - (abstandX + rx - luftX) / 2, y: 0.5 - 0.07, aufAkzent: false),
                .init(text: zahl("space-slide"), x: 0.5 + 0.04, y: (abstandY + ry - luftY) / 2, aufAkzent: false),
                .init(text: zahl("space-slide"), x: 0.5 + 0.04, y: 1 - (abstandY + ry - luftY) / 2, aufAkzent: false),
            ])

        // Block spacing: two paragraphs of three lines each, the last shorter; in the gap between them only the dimension line, the number beside it.
        // Paragraphs, line and number sit as a group centered on the slide.
        let band = fy(px("space-block"))
        let absatz = 2 * 0.034 + 0.02
        let y0 = (1 - (2 * absatz + band)) / 2
        let bb = 0.6, bx = (1 - (bb + 0.11)) / 2
        let yBand = y0 + absatz
        let klammerX = bx + bb + 0.03
        let block = AbstandsSchema(
            titel: "\(w("Blockabstand")) \(zahl("space-block")) px",
            schema: KlassenSchema(flaechen: zeilen(x: bx, y: y0, breite: bb) + zeilen(x: bx, y: yBand + band, breite: bb)
                                  + senkrecht(klammerX, yBand, band)),
            masse: [.init(text: zahl("space-block"), x: klammerX + 0.05, y: yBand + band / 2, aufAkzent: false)])

        // Column spacing: two boxes side by side; in the gap between them nothing, below it the dimension line with the number.
        let luecke = fx(px("space-gap")), spalte = (1 - 2 * rx - luecke) / 2
        let oben = 0.2, hoehe = 0.5
        let spalten = AbstandsSchema(
            titel: "\(w("Spaltenabstand")) \(zahl("space-gap")) px",
            schema: KlassenSchema(flaechen: [
                F(x: rx, y: oben, breite: spalte, hoehe: hoehe, art: .kasten),
                F(x: rx + spalte + luecke, y: oben, breite: spalte, hoehe: hoehe, art: .kasten),
            ] + waagrecht(rx + spalte, oben + hoehe + 0.07, luecke)),
            masse: [.init(text: zahl("space-gap"), x: rx + spalte + luecke / 2, y: oben + hoehe + 0.14, aufAkzent: false)])
        return [rand, block, spalten]
    }

    // MARK: Size slides

    /// The steps from top to bottom, from largest to smallest: step, usage on the left, and sample texts from long to short.
    /// Which text is used is decided by the width: for a large step only a short one fits.
    private static let groessenZeilen: [(stufe: Groessenstufe, rolle: String, ueberschrift: Bool, texte: [String])] = [
        (.xxxxl, "Große Zahl", true, ["42 % weniger", "42 %"]),
        (.xxxl, "Titelfolie", true, ["Barrierefreie Folien", "Barrierefrei", "Async"]),
        (.xxl, "Folientitel", true, ["Strukturierte Nebenläufigkeit", "Strukturierte Tasks", "Tasks"]),
        (.xl, "Überschrift", true, ["Klarer Lebenszyklus", "Lebenszyklus"]),
        (.lg, "Untertitel", false, ["Swift Concurrency ohne Callback-Chaos in der Praxis", "Swift Concurrency in der Praxis", "Concurrency"]),
        (.md, "Text", false, ["Wird der übergeordnete Task abgebrochen, enden auch alle seine Kinder.", "Kinder enden mit dem Eltern-Task."]),
        (.sm, "Quelle", false, ["Quelle: Swift Evolution, SE-0296, Structured Concurrency", "Quelle: SE-0296"]),
    ]
    private static let zeilenabstand = 18.0
    /// Left column: step above the usage, right-aligned; plus the gap to the sample text.
    private static let beschriftungsspalte = 280.0
    private static let beschriftungsbreite = 280.0 + 40.0

    private static func px(_ theme: Theme, _ token: String) -> Double { Double(theme.wert(token).dropLast(2)) ?? 0 }

    /// Height of a row at real size: font size times line height (headings and text each have one) plus spacing.
    private static func zeilenhoehe(_ zeile: (stufe: Groessenstufe, rolle: String, ueberschrift: Bool, texte: [String]), _ theme: Theme) -> Double {
        let hoehe = Double(theme.wert(zeile.ueberschrift ? "line-height-heading" : "line-height-text")) ?? 1.3
        // The label on the left has two lines (step above the usage, set small) and determines the height for small steps.
        let beschriftung = 2 * theme.groesse(.sm) * 1.2
        return max(theme.groesse(zeile.stufe) * hoehe, beschriftung) + zeilenabstand
    }

    /// Height that all seven rows need at real size.
    public func benoetigteHoehe(_ theme: Theme) -> Double {
        Self.groessenZeilen.map { Self.zeilenhoehe($0, theme) }.reduce(0, +)
    }

    /// One slide if all steps fit within the margin, otherwise two: the large ones (4xl, 3xl) and the rest.
    private static func groessenFolien(fuer theme: Theme) -> [Slide] {
        func w(_ text: String) -> String { Lokalisierung.anzeige(text) }
        let verfuegbar = Double(FolienGeruest.hoehe) - 2 * px(theme, "space-slide")
        let textbreite = Double(FolienGeruest.breite) - 2 * px(theme, "space-slide") - beschriftungsbreite - 40
        let kopf = #"<h2 class="visually-hidden">\#(w("Größenstufen"))</h2>"# + "\n"
        let ueberschriftStil = "font-family: var(--font-heading); font-weight: var(--font-weight-heading); letter-spacing: var(--letter-spacing-heading); line-height: var(--line-height-heading)"

        func zeile(_ z: (stufe: Groessenstufe, rolle: String, ueberschrift: Bool, texte: [String])) -> String {
            // The longest text that fits the width (rough estimate of character width).
            let faktor = z.ueberschrift ? 0.62 : 0.52
            let breite = theme.groesse(z.stufe) * faktor
            let text = z.texte.map(w).first { Double($0.count) * breite <= textbreite } ?? w(z.texte.last ?? "")
            let klassen = z.stufe == .lg ? "\(z.stufe.klasse) muted" : z.stufe.klasse
            let stil = "margin: 0; white-space: nowrap" + (z.ueberschrift ? "; \(ueberschriftStil)" : "")
            let rand = Int(zeilenabstand / 2)
            return """
              <p class="muted size-sm" style="margin: 0; padding: \(rand)px 40px \(rand)px 0; text-align: right; line-height: 1.2"><strong style="font-family: var(--font-code); color: var(--color-text)">\(z.stufe.rawValue)</strong><br>\(w(z.rolle))</p>
              <p class="\(klassen)" style="\(stil); padding: \(rand)px 0 \(rand)px 40px">\(text)</p>
            """
        }
        func folie(_ id: String, _ zeilen: ArraySlice<(stufe: Groessenstufe, rolle: String, ueberschrift: Bool, texte: [String])>) -> Slide {
            // All rows in one grid: the line between the columns is a single stroke over the whole height (background),
            // not a border per row that would break at the row boundaries.
            let linie = "background: linear-gradient(var(--color-box-border), var(--color-box-border)) \(Int(beschriftungsspalte))px 0 / 2px 100% no-repeat"
            let raster = #"<div style="display: grid; grid-template-columns: \#(Int(beschriftungsspalte))px 1fr; align-items: center; \#(linie)">"#
            return Slide(id: id, html: kopf + zentriert + "\n" + raster + "\n" + zeilen.map(zeile).joined(separator: "\n") + "\n</div>\n</div>")
        }
        let alle = groessenZeilen[...]
        let bedarf = groessenZeilen.map { zeilenhoehe($0, theme) }.reduce(0, +)
        guard bedarf > verfuegbar else { return [folie("groessen", alle)] }
        return [folie("groessen-gross", alle.prefix(2)), folie("groessen-klein", alle.dropFirst(2))]
    }

    /// Sample slides of the preview; several if a single one would get too full. Each without Befunde. Kept calm:
    /// little content, centered, no visible title that only repeats the group name.
    public var musterfolien: [Slide] {
        // Texts in the app language: the preview belongs to the UI, not to a deck.
        func w(_ text: String) -> String { Lokalisierung.anzeige(text) }
        func folie(_ id: String, titel: String, sichtbar: Bool = false, _ inhalt: String) -> Slide {
            let h1 = sichtbar ? "" : #"<h2 class="visually-hidden">\#(w(titel))</h2>"# + "\n"
            return Slide(id: id, html: h1 + Self.zentriert + "\n" + inhalt + "\n</div>")
        }
        // Content as from a developer talk about Swift Concurrency – this way you see the Theme on real slides.
        switch self {
        case .farben:
            // All colors in one real slide: title and subtitle, text with link and source, below it surface and accent.
            let link = #"<a href="https://www.swift.org/documentation/">\#(w("der Swift-Dokumentation"))</a>"#
            return [folie("farben", titel: "Farben", sichtbar: true, """
            <hgroup>
              <h2>\(w("Async/Await in der Praxis"))</h2>
              <p>\(w("Swift Concurrency ohne Callback-Chaos"))</p>
            </hgroup>
            <p>\(L("Strukturierte Nebenläufigkeit macht asynchronen Code lesbar – mehr dazu in \(link)."))</p>
            <p class="muted">\(w("Quelle: Swift Evolution, SE-0296"))</p>
            <ul class="group-horizontal">
              <li>\(w("Callbacks"))</li>
              <li><mark>async/await</mark></li>
            </ul>
            """)]
        case .schrift:
            // A single slide as from a talk: title with subtitle (the title wraps so you can see the line height),
            // a paragraph with a bold word, inline code and link, a list, a code block with the characters by which you tell fonts
            // apart (0 O, 1 l I), and the source as secondary text. All three fonts are thus in use.
            let fett = "<strong>\(w("klaren Lebenszyklus"))</strong>"
            let link = #"<a href="https://www.swift.org/documentation/">\#(w("der Swift-Dokumentation"))</a>"#
            let gruppe = "<code>withTaskGroup</code>"
            return [folie("schrift", titel: "Schrift", sichtbar: true, """
            <hgroup>
              <h2>\(w("Warum strukturierte Nebenläufigkeit Fehler früher sichtbar macht"))</h2>
              <p>\(w("Swift Concurrency ohne Callback-Chaos"))</p>
            </hgroup>
            <p>\(L("Tasks haben einen \(fett): Wird der übergeordnete Task abgebrochen, enden auch alle Kinder – siehe \(link)."))</p>
            <ul>
              <li>\(L("\(gruppe) wartet auf alle Kinder"))</li>
              <li>\(w("Abbruch wird automatisch weitergegeben"))</li>
            </ul>
            <pre><code class="language-swift">try await group.next()   // 0 O · 1 l I → { }</code></pre>
            <p class="muted size-sm">\(w("Quelle: Swift Evolution, SE-0296"))</p>
            """)]
        case .groessen:
            return Self.groessenFolien(fuer: .standard)
        case .abstaende:
            return []
        case .kaesten:
            let actor = "<code>@MainActor</code>"
            let texte = [CalloutVariante.info: w("Verfügbar ab Swift 5.5"), .erfolg: w("Alle Tests laufen parallel durch"),
                         .warnung: w("Data Races sind ab Swift 6 Fehler"), .fehler: w("Typ ist nicht Sendable")]
            return [folie("kaesten", titel: "Kästen", """
            <ol class="flow-horizontal">
              <li>Build</li>
              <li><mark>Test</mark></li>
              <li>Deploy</li>
            </ol>
            <div class="columns">
              <div class="box" style="align-content: center"><p>\(L("UI-Code läuft auf dem \(actor)"))</p></div>
              <pre><code>try await api.fetch()</code></pre>
            </div>
            """), folie("callouts", titel: "Callouts", CalloutVariante.allCases.map {
                #"<div class="callout-\#($0.rawValue)"><p>\#(texte[$0] ?? "")</p></div>"#
            }.joined(separator: "\n"))]
        case .diagramme:
            func zeile(_ name: String, _ werte: [Int]) -> String {
                "  <tr>\n    <th scope=\"row\">\(name)</th>\n" + werte.map { "    <td>\($0)</td>\n" }.joined() + "  </tr>\n"
            }
            let reihen = (1...3).map { "    <th scope=\"col\">\(w("Reihe \($0)"))</th>\n" }.joined()
            let balken = "<table class=\"chart-bar\">\n  <caption>\(w("Umsatz je Quartal"))</caption>\n  <tr>\n    <td></td>\n\(reihen)  </tr>\n"
                + zeile("Q1", [30, 22, 14]) + zeile("Q2", [50, 31, 20]) + zeile("Q3", [38, 40, 26]) + "</table>"
            let teile = (1...6).map { zeile(w("Reihe \($0)"), [[30, 22, 18, 14, 10, 6][$0 - 1]]) }.joined()
            let donut = "<table class=\"chart-donut push-center\">\n  <caption class=\"push-center\">\(w("Anteile"))</caption>\n  <tr>\n    <td></td>\n    <th scope=\"col\">\(w("Anteil"))</th>\n  </tr>\n" + teile + "  <tfoot>\n    <tr>\n      <th scope=\"row\">\(w("Gesamt"))</th>\n      <td>100 %</td>\n    </tr>\n  </tfoot>\n</table>"
            let kopf = "  <tr>\n    <th scope=\"col\">\(w("Quartal"))</th>\n    <th scope=\"col\">\(w("Reihe 1"))</th>\n    <th scope=\"col\">\(w("Reihe 2"))</th>\n  </tr>\n"
            func tzeile(_ q: String, _ a: Int, _ b: Int) -> String {
                "  <tr>\n    <th scope=\"row\">\(q)</th>\n    <td>\(a)</td>\n    <td>\(b)</td>\n  </tr>\n"
            }
            let tabelle = "<table>\n  <caption>\(w("Umsatz je Quartal"))</caption>\n" + kopf + tzeile("Q1", 30, 22) + tzeile("Q2", 50, 31) + tzeile("Q3", 38, 40) + "</table>"
            return [folie("diagramme-balken", titel: "Diagramme", balken), folie("diagramme-donut", titel: "Donutdiagramm", donut), folie("diagramme-tabelle", titel: "Tabelle", tabelle)]
        case .code:
            return [folie("code", titel: "Code", """
            <pre><code class="language-swift">// \(w("Lädt alle Vorträge parallel"))
            func loadTalks(_ ids: [Talk.ID]) async throws -&gt; [Talk] {
                try await withThrowingTaskGroup(of: Talk.self) { group in
                    for id in ids { group.addTask { try await api.talk(id) } }
                    return try await group.reduce(into: []) { $0.append($1) }
                }
            }</code></pre>
            """)]
        }
    }
}

/// Section of a Token group in the Theme editor; without a title the group's name applies.
public struct TokenAbschnitt: Equatable, Sendable {
    public let titel: String?
    public let tokens: [TokenDefinition]
    public let fussnote: String?
}

/// A spacing schema with title and the numbers the app places above it (fractions of the slide, center of the number).
public struct AbstandsSchema: Equatable, Sendable {
    public struct Mass: Equatable, Sendable {
        public let text: String
        public let x: Double, y: Double
        /// Sits on an accent surface (font „Text auf Akzent“) or beside it.
        public let aufAkzent: Bool
    }
    public let titel: String
    public let schema: KlassenSchema
    public let masse: [Mass]
    /// Without rounded corners (the slide margin: stripes and content area are pure rectangles).
    public var eckig = false
}
