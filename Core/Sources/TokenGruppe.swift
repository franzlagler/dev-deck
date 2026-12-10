import Foundation

/// Gruppe von Tokens im Theme-Editor. Jede Gruppe hat eigene Musterfolien, die nur zeigen, was sie betrifft –
/// so bleibt die Vorschau groß genug, und neue Elemente kommen auf die Folie ihrer Gruppe (oder auf eine weitere).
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

    /// Abschnitte im Theme-Editor: meist einer; bei den Kästen stehen die Callouts in einem eigenen Abschnitt mit
    /// einer gemeinsamen Erklärung statt acht fast gleicher Beschreibungen, bei den Diagrammen die Tabellen.
    public var abschnitte: [TokenAbschnitt] {
        if self == .schrift {
            // Schriften, dann alles zu den Überschriften beisammen, dann der Text.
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

    /// Die Tokens der Gruppe in Schema-Reihenfolge.
    public var tokens: [TokenDefinition] { TokenSchema.tokens.filter { $0.gruppe == self } }

    /// Hülle der Musterfolien: Inhalt mittig, Spalten dehnen sich nicht auf die volle Höhe.
    static let zentriert = #"<div style="height: 100%; display: flex; flex-direction: column; justify-content: center">"#

    /// Musterfolien für ein Theme: Bei den Größen hängen sie von den Werten ab (eine Folie, wenn alle Stufen in echter Größe passen,
    /// sonst zwei); sonst sind sie die allgemeinen.
    public func musterfolien(fuer theme: Theme) -> [Slide] {
        switch self {
        case .groessen: Self.groessenFolien(fuer: theme)
        case .abstaende: []   // Die Abstände zeigt `abstandsSchemas(fuer:)`.
        default: musterfolien
        }
    }

    // MARK: Abstandsschemas

    /// Drei Schemas für die Abstände, gezeichnet wie die der Klassen-Referenz (ADR 0051): graue Flächen für Titel und Text, der Abstand in
    /// der Akzentfarbe, der Inhaltsbereich gestrichelt. Die Maße stehen im echten Verhältnis zur Folie: 96 px Rand sind 96 von 1920 px.
    /// Die Zahlen setzt die App darüber, sie stehen in `masse` als Anteile der Folie.
    public func abstandsSchemas(fuer theme: Theme) -> [AbstandsSchema] {
        guard self == .abstaende else { return [] }
        typealias F = KlassenSchema.Flaeche
        func w(_ text: String) -> String { Lokalisierung.anzeige(text) }
        func px(_ token: String) -> Double { Self.px(theme, token) }
        func zahl(_ token: String) -> String { "\(Int(px(token).rounded()))" }
        func fx(_ wert: Double) -> Double { wert / Double(FolienGeruest.breite) }
        func fy(_ wert: Double) -> Double { wert / Double(FolienGeruest.hoehe) }
        let rx = fx(px("space-slide")), ry = fy(px("space-slide"))

        // Nur Maßlinien mit Endstrichen und der Zahl, keine Flächen. Die Linien haben die echte Länge im Verhältnis zur Folie.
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

        // Folienrand: der Inhaltsbereich als leerer Kasten, an jeder Kante eine Maßlinie bis zu ihm. Sie beginnt ein Stück vor der
        // Folienkante und endet knapp vor dem Kasten, damit sie nirgends klebt.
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

        // Blockabstand: zwei Absätze aus je drei Zeilen, die letzte kürzer; im Abstand dazwischen steht nur die Maßlinie, die Zahl daneben.
        // Absätze, Linie und Zahl liegen als Gruppe mittig auf der Folie.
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

        // Spaltenabstand: zwei Kästen nebeneinander; im Abstand dazwischen nichts, darunter die Maßlinie mit der Zahl.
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

    // MARK: Größenfolien

    /// Die Stufen von oben nach unten, von der größten zur kleinsten: Stufe, Verwendung links und Beispieltexte von lang nach kurz.
    /// Welcher Text steht, entscheidet die Breite: Bei einer großen Stufe passt nur ein kurzer.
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
    /// Linke Spalte: Stufe über der Verwendung, rechtsbündig; dazu der Abstand zum Beispieltext.
    private static let beschriftungsspalte = 280.0
    private static let beschriftungsbreite = 280.0 + 40.0

    private static func px(_ theme: Theme, _ token: String) -> Double { Double(theme.wert(token).dropLast(2)) ?? 0 }

    /// Höhe einer Zeile in echter Größe: Schriftgröße mal Zeilenhöhe (Überschriften und Text haben je eine) plus Abstand.
    private static func zeilenhoehe(_ zeile: (stufe: Groessenstufe, rolle: String, ueberschrift: Bool, texte: [String]), _ theme: Theme) -> Double {
        let hoehe = Double(theme.wert(zeile.ueberschrift ? "line-height-heading" : "line-height-text")) ?? 1.3
        // Die Beschriftung links hat zwei Zeilen (Stufe über der Verwendung, klein gesetzt) und bestimmt bei kleinen Stufen die Höhe.
        let beschriftung = 2 * theme.groesse(.sm) * 1.2
        return max(theme.groesse(zeile.stufe) * hoehe, beschriftung) + zeilenabstand
    }

    /// Höhe, die alle sieben Zeilen in echter Größe brauchen.
    public func benoetigteHoehe(_ theme: Theme) -> Double {
        Self.groessenZeilen.map { Self.zeilenhoehe($0, theme) }.reduce(0, +)
    }

    /// Eine Folie, wenn alle Stufen in den Rand passen, sonst zwei: die großen (4xl, 3xl) und die übrigen.
    private static func groessenFolien(fuer theme: Theme) -> [Slide] {
        func w(_ text: String) -> String { Lokalisierung.anzeige(text) }
        let verfuegbar = Double(FolienGeruest.hoehe) - 2 * px(theme, "space-slide")
        let textbreite = Double(FolienGeruest.breite) - 2 * px(theme, "space-slide") - beschriftungsbreite - 40
        let kopf = #"<h2 class="visually-hidden">\#(w("Größenstufen"))</h2>"# + "\n"
        let ueberschriftStil = "font-family: var(--font-heading); font-weight: var(--font-weight-heading); letter-spacing: var(--letter-spacing-heading); line-height: var(--line-height-heading)"

        func zeile(_ z: (stufe: Groessenstufe, rolle: String, ueberschrift: Bool, texte: [String])) -> String {
            // Der längste Text, der in die Breite passt (grobe Schätzung der Zeichenbreite).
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
            // Alle Zeilen in einem Raster: Die Linie zwischen den Spalten ist ein einziger Strich über die ganze Höhe (Hintergrund),
            // nicht ein Rand je Zeile, der an den Zeilengrenzen abbräche.
            let linie = "background: linear-gradient(var(--color-box-border), var(--color-box-border)) \(Int(beschriftungsspalte))px 0 / 2px 100% no-repeat"
            let raster = #"<div style="display: grid; grid-template-columns: \#(Int(beschriftungsspalte))px 1fr; align-items: center; \#(linie)">"#
            return Slide(id: id, html: kopf + zentriert + "\n" + raster + "\n" + zeilen.map(zeile).joined(separator: "\n") + "\n</div>\n</div>")
        }
        let alle = groessenZeilen[...]
        let bedarf = groessenZeilen.map { zeilenhoehe($0, theme) }.reduce(0, +)
        guard bedarf > verfuegbar else { return [folie("groessen", alle)] }
        return [folie("groessen-gross", alle.prefix(2)), folie("groessen-klein", alle.dropFirst(2))]
    }

    /// Musterfolien der Vorschau; mehrere, wenn eine allein zu voll würde. Jede ohne Befunde. Ruhig gehalten:
    /// wenig Inhalt, mittig, kein sichtbarer Titel, der nur den Gruppennamen wiederholt.
    public var musterfolien: [Slide] {
        // Texte in der App-Sprache: Die Vorschau gehört zur Oberfläche, nicht zu einem Deck.
        func w(_ text: String) -> String { Lokalisierung.anzeige(text) }
        func folie(_ id: String, titel: String, sichtbar: Bool = false, _ inhalt: String) -> Slide {
            let h1 = sichtbar ? "" : #"<h2 class="visually-hidden">\#(w(titel))</h2>"# + "\n"
            return Slide(id: id, html: h1 + Self.zentriert + "\n" + inhalt + "\n</div>")
        }
        // Inhalt wie aus einem Entwickler-Vortrag über Swift Concurrency – so sieht man das Theme an echten Folien.
        switch self {
        case .farben:
            // Alle Farben in einer echten Folie: Titel und Untertitel, Text mit Link und Quelle, darunter Fläche und Akzent.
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
            // Eine einzige Folie wie aus einem Vortrag: Titel mit Untertitel (der Titel bricht um, damit man die Zeilenhöhe sieht),
            // ein Absatz mit fettem Wort, Inline-Code und Link, eine Liste, ein Code-Block mit den Zeichen, an denen man Schriften
            // unterscheidet (0 O, 1 l I), und die Quelle als Nebentext. Alle drei Schriften stehen so im Gebrauch.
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

/// Abschnitt einer Token-Gruppe im Theme-Editor; ohne Titel gilt der Name der Gruppe.
public struct TokenAbschnitt: Equatable, Sendable {
    public let titel: String?
    public let tokens: [TokenDefinition]
    public let fussnote: String?
}

/// Ein Schema der Abstände mit Titel und den Zahlen, die die App darüber setzt (Anteile der Folie, Mitte der Zahl).
public struct AbstandsSchema: Equatable, Sendable {
    public struct Mass: Equatable, Sendable {
        public let text: String
        public let x: Double, y: Double
        /// Steht auf einer Akzentfläche (Schrift „Text auf Akzent“) oder daneben.
        public let aufAkzent: Bool
    }
    public let titel: String
    public let schema: KlassenSchema
    public let masse: [Mass]
    /// Ohne abgerundete Ecken (der Folienrand: Streifen und Inhaltsbereich sind reine Rechtecke).
    public var eckig = false
}
