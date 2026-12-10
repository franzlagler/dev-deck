import Foundation

/// Element: ein Stück HTML, das man über „Einfügen“ an der Cursorposition einer Slide einsetzt –
/// mit barrierefreiem Markup und Platzhaltern. Nach dem Einfügen gewöhnliches HTML.
public enum FolienElement: String, CaseIterable, Sendable {
    case liste, nummerierteListe, beschreibungsliste, zitat, bild, bildMitUnterschrift, video, tabelle, codeBlock
    case balkendiagramm, donutdiagramm
    case kasten, callout, ablauf, gruppe, hierarchie, zyklus, matrix, pyramide, vergleich, spalten

    public static let gruppen = ["Text", "Medien", "Daten", "Bausteine", "Anordnung"]

    /// Name einer Gruppe in der App-Sprache; `gruppen` und `gruppe` bleiben deutsche Kennungen.
    public static func gruppenName(_ gruppe: String) -> String { Lokalisierung.anzeige(gruppe) }

    public var name: String { Lokalisierung.anzeige(quellName) }

    private var quellName: String {
        switch self {
        case .liste: "Liste"
        case .nummerierteListe: "Nummerierte Liste"
        case .beschreibungsliste: "Beschreibungsliste"
        case .zitat: "Zitat"
        case .bild: "Bild"
        case .bildMitUnterschrift: "Bild mit Bildunterschrift"
        case .video: "Video"
        case .tabelle: "Tabelle"
        case .codeBlock: "Code-Block"
        case .balkendiagramm: "Balkendiagramm"
        case .donutdiagramm: "Donutdiagramm"
        case .kasten: "Kasten"
        case .callout: "Callout"
        case .ablauf: "Ablauf"
        case .gruppe: "Gruppe"
        case .hierarchie: "Hierarchie"
        case .zyklus: "Zyklus"
        case .matrix: "Matrix"
        case .pyramide: "Pyramide"
        case .vergleich: "Vergleich"
        case .spalten: "Spalten"
        }
    }

    public var gruppe: String {
        switch self {
        case .liste, .nummerierteListe, .beschreibungsliste, .zitat: "Text"
        case .bild, .bildMitUnterschrift, .video: "Medien"
        case .tabelle, .codeBlock, .balkendiagramm, .donutdiagramm: "Daten"
        case .kasten, .callout, .ablauf, .gruppe, .hierarchie, .zyklus, .matrix, .pyramide, .vergleich: "Bausteine"
        case .spalten: "Anordnung"
        }
    }

    /// Kurze Beschreibung in der Liste unter dem Namen.
    public var beschreibung: String { Lokalisierung.anzeige(quellBeschreibung) }

    private var quellBeschreibung: String {
        switch self {
        case .liste: "Aufzählung mit Punkten"
        case .nummerierteListe: "Schritte in fester Reihenfolge"
        case .beschreibungsliste: "Begriffe mit Erklärung"
        case .zitat: "Zitat mit Quelle"
        case .bild: "Bild aus den Medien des Decks"
        case .bildMitUnterschrift: "Bild mit Beschriftung darunter"
        case .video: "Mit Untertiteln oder Beschreibung"
        case .tabelle: "Mit Kopfzellen und Beschriftung"
        case .codeBlock: "Code mit Hervorhebung und Schritten"
        case .balkendiagramm: "Werte als Balken, aus einer Tabelle"
        case .donutdiagramm: "Anteile am Ganzen, aus einer Tabelle"
        case .kasten: "Umrandeter Inhalt"
        case .callout: "Getönter Hinweis: Info, Erfolg, Warnung oder Fehler"
        case .ablauf: "Schritte mit Pfeilen"
        case .gruppe: "Kästen nebeneinander"
        case .hierarchie: "Baum aus verschachtelten Listen"
        case .zyklus: "Schritte im Kreislauf"
        case .matrix: "Vier Felder aus zwei Achsen"
        case .pyramide: "Ebenen, die aufeinander aufbauen"
        case .vergleich: "Optionen mit gleichen Kriterien"
        case .spalten: "Inhalt nebeneinander"
        }
    }

    /// Hinweis in der Galerie, z. B. wie man eine Variante bekommt.
    public var hinweis: String? { quellHinweis.map(Lokalisierung.anzeige) }

    private var quellHinweis: String? {
        switch self {
        case .ablauf: #"Untereinander: class="flow-vertical""#
        case .balkendiagramm: #"Waagerecht: class="chart-bar-horizontal", gestapelt: class="chart-bar-stacked""#
        default: nil
        }
    }

    /// Bild, Tabelle und Code-Block brauchen Angaben, sonst entstünde ein Befund oder nichts Sinnvolles.
    public var brauchtDialog: Bool {
        switch self {
        case .bild, .bildMitUnterschrift, .video, .tabelle, .codeBlock, .callout: true
        default: false
        }
    }

    /// Zusätzliche Suchwörter, auch englisch, damit „table“ oder „img“ zum Ziel führen.
    private var suchwoerter: String {
        switch self {
        case .liste: "aufzählung list ul bullet"
        case .nummerierteListe: "ol numbered nummer"
        case .beschreibungsliste: "dl dt dd description definition glossar begriff term"
        case .zitat: "quote blockquote"
        case .bild: "image img picture foto"
        case .bildMitUnterschrift: "figure caption figcaption"
        case .video: "video film movie mp4 captions untertitel"
        case .tabelle: "table"
        case .codeBlock: "pre snippet"
        case .balkendiagramm: "chart bar balken diagramm säulen"
        case .donutdiagramm: "chart donut torte kreis pie diagramm anteile"
        case .kasten: "box"
        case .callout: "hinweis note info success erfolg warning warnung achtung error fehler danger alert"
        case .ablauf: "flow flow-horizontal flow-vertical schritte prozess"
        case .gruppe: "group group-horizontal group-vertical"
        case .hierarchie: "hierarchy baum tree"
        case .zyklus: "cycle kreislauf kreis loop zirkel"
        case .matrix: "matrix 2x2 quadrant felder achsen"
        case .pyramide: "pyramid ebenen stufen schichten"
        case .vergleich: "comparison compare gegenüberstellung versus vs"
        case .spalten: "columns"
        }
    }

    /// Elemente, deren Name oder Suchwörter mit allen eingegebenen Wörtern beginnen.
    public static func suche(_ eingabe: String) -> [FolienElement] {
        let anfragen = eingabe.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        guard !anfragen.isEmpty else { return allCases }
        return allCases.filter { element in
            let woerter = (element.name + " " + element.suchwoerter).lowercased()
                .split { $0.isWhitespace || $0 == "-" }.map(String.init)
            return anfragen.allSatisfy { anfrage in woerter.contains { $0.hasPrefix(anfrage) } }
        }
    }

    // MARK: HTML

    /// HTML der Elemente ohne Dialog; `nil` bei Bild, Tabelle und Code-Block.
    public func html(in deck: Deck) -> String? {
        let p = Platzhalter(deutsch: deck.sprache.lowercased().hasPrefix("de"))
        switch self {
        case .liste:
            return "<ul>\n  <li>\(p.punkt1)</li>\n  <li>\(p.punkt2)</li>\n</ul>"
        case .nummerierteListe:
            return "<ol>\n  <li>\(p.schritt1)</li>\n  <li>\(p.schritt2)</li>\n</ol>"
        case .beschreibungsliste:
            return "<dl>\n  <dt>\(p.begriff1)</dt>\n  <dd>\(p.erklaerung1)</dd>\n  <dt>\(p.begriff2)</dt>\n  <dd>\(p.erklaerung2)</dd>\n</dl>"
        case .zitat:
            return "<figure>\n  <blockquote>\n    <p>\(p.zitat)</p>\n  </blockquote>\n  <figcaption>– \(p.quelle)</figcaption>\n</figure>"
        case .kasten:
            return "<div class=\"box\">\n  <p>\(p.kasten)</p>\n</div>"
        case .ablauf:
            return "<ol class=\"flow-horizontal\">\n  <li>\(p.schritt1)</li>\n  <li>\(p.schritt2)</li>\n  <li>\(p.schritt3)</li>\n</ol>"
        case .gruppe:
            return "<ul class=\"group-horizontal\">\n  <li>\(p.erstes)</li>\n  <li>\(p.zweites)</li>\n  <li>\(p.drittes)</li>\n</ul>"
        case .hierarchie:
            return "<ul class=\"hierarchy\">\n  <li>\(p.oben)\n    <ul>\n      <li>\(p.links)</li>\n      <li>\(p.rechts)</li>\n    </ul>\n  </li>\n</ul>"
        case .balkendiagramm:
            return diagrammTabelle("chart-bar", p.umsatzTitel, reihen: [p.jahr], zeilen: [("Q1", [30]), ("Q2", [50]), ("Q3", [38]), ("Q4", [62])])
        case .donutdiagramm:
            return diagrammTabelle("chart-donut", p.anteileTitel, reihen: [p.anteil],
                                   zeilen: [(p.optionA, [50]), (p.optionB, [30]), (p.optionC, [20])])
        case .zyklus:
            return "<ol class=\"cycle\">\n  <li>\(p.schritt1)</li>\n  <li>\(p.schritt2)</li>\n  <li>\(p.schritt3)</li>\n</ol>"
        case .pyramide:
            return "<ol class=\"pyramid\">\n  <li>\(p.spitze)</li>\n  <li>\(p.mitte)</li>\n  <li>\(p.basis)</li>\n</ol>"
        case .matrix:
            return """
            <table class="matrix">
              <caption>\(p.matrixTitel)</caption>
              <tr>
                <td></td>
                <th scope="col">\(p.wenigAufwand)</th>
                <th scope="col">\(p.vielAufwand)</th>
              </tr>
              <tr>
                <th scope="row">\(p.vielNutzen)</th>
                <td>\(p.feldSofort)</td>
                <td>\(p.feldPlanen)</td>
              </tr>
              <tr>
                <th scope="row">\(p.wenigNutzen)</th>
                <td>\(p.feldNebenbei)</td>
                <td>\(p.feldVermeiden)</td>
              </tr>
            </table>
            """
        case .vergleich:
            return """
            <table class="comparison">
              <caption>\(p.vergleichTitel)</caption>
              <tr>
                <td></td>
                <th scope="col">\(p.optionA)</th>
                <th scope="col">\(p.optionB)</th>
              </tr>
              <tr>
                <th scope="row">\(p.kriterium1)</th>
                <td>\(p.wert)</td>
                <td>\(p.wert)</td>
              </tr>
              <tr>
                <th scope="row">\(p.kriterium2)</th>
                <td>\(p.wert)</td>
                <td>\(p.wert)</td>
              </tr>
            </table>
            """
        case .spalten:
            return "<div class=\"columns\">\n  <div>\n    <p>\(p.spalte1)</p>\n  </div>\n  <div>\n    <p>\(p.spalte2)</p>\n  </div>\n</div>"
        case .bild, .bildMitUnterschrift, .video, .tabelle, .codeBlock, .callout:
            return nil
        }
    }

    /// Quelle eines Diagramms (ADR 0042): Tabelle mit Beschriftung, Kopfzeile und Kopfspalte.
    private func diagrammTabelle(_ klasse: String, _ titel: String, reihen: [String], zeilen: [(String, [Int])]) -> String {
        var html = "<table class=\"\(klasse)\">\n  <caption>\(titel)</caption>\n  <tr>\n    <td></td>\n"
        for reihe in reihen { html += "    <th scope=\"col\">\(reihe)</th>\n" }
        html += "  </tr>\n"
        for (name, werte) in zeilen {
            html += "  <tr>\n    <th scope=\"row\">\(name)</th>\n"
            for wert in werte { html += "    <td>\(wert)</td>\n" }
            html += "  </tr>\n"
        }
        return html + "</table>"
    }

    /// Tabelle mit Kopfzellen (`scope`) und optionaler Beschriftung; 1–20 Zeilen, 1–10 Spalten.
    public static func tabelle(zeilen: Int, spalten: Int, beschriftung: String, kopfzeile: Bool, kopfspalte: Bool,
                               in deck: Deck) -> String {
        let p = Platzhalter(deutsch: deck.sprache.lowercased().hasPrefix("de"))
        let zeilen = min(max(zeilen, 1), 20), spalten = min(max(spalten, 1), 10)
        var html = "<table>\n"
        let titel = beschriftung.trimmingCharacters(in: .whitespacesAndNewlines)
        if !titel.isEmpty { html += "  <caption>\(CodeBlock.maskiert(titel))</caption>\n" }
        if kopfzeile {
            html += "  <tr>\n"
            if kopfspalte { html += "    <td></td>\n" }
            for s in 1...spalten { html += "    <th scope=\"col\">\(p.spalte) \(s)</th>\n" }
            html += "  </tr>\n"
        }
        for z in 1...zeilen {
            html += "  <tr>\n"
            if kopfspalte { html += "    <th scope=\"row\">\(p.zeile) \(z)</th>\n" }
            for _ in 1...spalten { html += "    <td>–</td>\n" }
            html += "  </tr>\n"
        }
        return html + "</table>"
    }

    /// Callout der gewählten Variante – ohne Bezeichnung: Die setzt die App mit dem Symbol davor (ADR 0026).
    /// Der Text kommt aus dem gleichen Editor wie die Notizen (Markdown: Absätze, Listen, fett, kursiv; alles andere
    /// maskiert). Ohne eigenen Text ein Platzhalter.
    public static func callout(_ variante: CalloutVariante, text: String, in deck: Deck) -> String {
        let p = Platzhalter(deutsch: deck.sprache.lowercased().hasPrefix("de"))
        let eigener = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let inhalt = eigener.isEmpty ? "<p>\(p.hinweistext)</p>" : NotizenHTML.html(eigener)
        let eingerueckt = inhalt.split(separator: "\n").map { "  " + $0 }.joined(separator: "\n")
        return "<div class=\"callout-\(variante.rawValue)\">\n\(eingerueckt)\n</div>"
    }

    /// Bild mit Bildunterschrift; Textalternative aus dem Medium.
    public static func bildMitUnterschrift(medium: String, unterschrift: String, in deck: Deck) -> String {
        let p = Platzhalter(deutsch: deck.sprache.lowercased().hasPrefix("de"))
        let text = unterschrift.trimmingCharacters(in: .whitespacesAndNewlines)
        return "<figure>\n  \(deck.bildHTML(fuerMedium: medium))\n  <figcaption>\(text.isEmpty ? p.unterschrift : CodeBlock.maskiert(text))</figcaption>\n</figure>"
    }
}

/// Variante eines Callouts; der Rohwert ist die Klasse im HTML.
public enum CalloutVariante: String, CaseIterable, Sendable {
    case info, erfolg = "success", warnung = "warning", fehler = "error"

    public var name: String {
        let name = switch self {
        case .info: "Info"
        case .erfolg: "Erfolg"
        case .warnung: "Warnung"
        case .fehler: "Fehler"
        }
        return Lokalisierung.anzeige(name)
    }

    /// Bezeichnung in der Sprache eines Decks – für das Symbol, das die App vor den Callout setzt (ADR 0026).
    public func bezeichnung(sprache: String) -> String {
        let p = Platzhalter(deutsch: sprache.lowercased().hasPrefix("de"))
        return switch self {
        case .info: p.info
        case .erfolg: p.erfolg
        case .warnung: p.warnung
        case .fehler: p.fehler
        }
    }

    /// Bezeichnungen in allen Sprachen der App – zum Erkennen einer früheren sichtbaren Bezeichnung.
    static var bekannteBezeichnungen: [CalloutVariante: [String]] {
        Dictionary(uniqueKeysWithValues: allCases.map { ($0, [$0.bezeichnung(sprache: "de"), $0.bezeichnung(sprache: "en")]) })
    }
}

private struct Platzhalter {
    let deutsch: Bool
    private func t(_ de: String, _ en: String) -> String { deutsch ? de : en }

    var punkt1: String { t("Erster Punkt", "First point") }
    var punkt2: String { t("Zweiter Punkt", "Second point") }
    var schritt1: String { t("Erster Schritt", "First step") }
    var schritt2: String { t("Zweiter Schritt", "Second step") }
    var schritt3: String { t("Dritter Schritt", "Third step") }
    var begriff1: String { t("Erster Begriff", "First term") }
    var erklaerung1: String { t("Erklärung des ersten Begriffs", "Explanation of the first term") }
    var begriff2: String { t("Zweiter Begriff", "Second term") }
    var erklaerung2: String { t("Erklärung des zweiten Begriffs", "Explanation of the second term") }
    var zitat: String { t("Zitat", "Quote") }
    var quelle: String { t("Quelle", "Source") }
    var kasten: String { t("Inhalt des Kastens", "Box content") }
    var info: String { t("Info", "Info") }
    var erfolg: String { t("Erfolg", "Success") }
    var warnung: String { t("Warnung", "Warning") }
    var fehler: String { t("Fehler", "Error") }
    var hinweistext: String { t("Text des Hinweises", "Text of the callout") }
    var erstes: String { t("Erstes", "First") }
    var zweites: String { t("Zweites", "Second") }
    var drittes: String { t("Drittes", "Third") }
    var oben: String { t("Oben", "Top") }
    var spitze: String { t("Spitze", "Top") }
    var mitte: String { t("Mitte", "Middle") }
    var basis: String { t("Basis", "Base") }
    var matrixTitel: String { t("Aufwand und Nutzen", "Effort and value") }
    var wenigAufwand: String { t("Wenig Aufwand", "Low effort") }
    var vielAufwand: String { t("Viel Aufwand", "High effort") }
    var vielNutzen: String { t("Hoher Nutzen", "High value") }
    var wenigNutzen: String { t("Geringer Nutzen", "Low value") }
    var feldSofort: String { t("Sofort umsetzen", "Do now") }
    var feldPlanen: String { t("Planen", "Plan") }
    var feldNebenbei: String { t("Nebenbei", "Fill-in") }
    var feldVermeiden: String { t("Vermeiden", "Avoid") }
    var vergleichTitel: String { t("Vergleich", "Comparison") }
    var optionA: String { t("Option A", "Option A") }
    var optionB: String { t("Option B", "Option B") }
    var kriterium1: String { t("Erstes Kriterium", "First criterion") }
    var kriterium2: String { t("Zweites Kriterium", "Second criterion") }
    var wert: String { t("Wert", "Value") }
    var umsatzTitel: String { t("Umsatz je Quartal", "Revenue per quarter") }
    var jahr: String { t("2025", "2025") }
    var anteileTitel: String { t("Anteile", "Shares") }
    var anteil: String { t("Anteil", "Share") }
    var optionC: String { t("Option C", "Option C") }
    var links: String { t("Links", "Left") }
    var rechts: String { t("Rechts", "Right") }
    var spalte1: String { t("Erste Spalte", "First column") }
    var spalte2: String { t("Zweite Spalte", "Second column") }
    var spalte: String { t("Spalte", "Column") }
    var zeile: String { t("Zeile", "Row") }
    var unterschrift: String { t("Bildunterschrift", "Caption") }
}

/// Fügt HTML an einer Cursorposition (UTF-16, wie NSTextView) in das HTML einer Slide ein:
/// in eigener Zeile, eingerückt wie die Umgebung, nie mitten in ein Tag oder einen Code-Block.
public enum Einfuegen {
    public struct Ergebnis: Equatable, Sendable {
        public let html: String
        /// Position direkt hinter dem eingefügten Element.
        public let cursor: Int
    }

    /// - Parameter cursor: zuletzt gesetzte Cursorposition; `nil` fügt am Ende ein.
    public static func fuegeEin(_ element: String, in html: String, cursor: Int?) -> Ergebnis {
        let text = html as NSString
        let laenge = text.length
        guard laenge > 0 else { return Ergebnis(html: element, cursor: (element as NSString).length) }
        var pos = min(max(cursor ?? laenge, 0), laenge)

        func letztes(_ muster: String, vor stelle: Int) -> Int? {
            let r = text.range(of: muster, options: .backwards, range: NSRange(location: 0, length: stelle))
            return r.location == NSNotFound ? nil : r.location
        }
        func naechstes(_ muster: String, ab stelle: Int) -> Int? {
            let r = text.range(of: muster, options: [], range: NSRange(location: stelle, length: laenge - stelle))
            return r.location == NSNotFound ? nil : r.location
        }

        // Im Code-Block: hinter </pre>.
        if let pre = letztes("<pre", vor: pos), pre > (letztes("</pre>", vor: pos) ?? -1) {
            pos = naechstes("</pre>", ab: pos).map { $0 + 6 } ?? laenge
        }
        // Im Tag: hinter dessen >.
        if let auf = letztes("<", vor: pos), auf > (letztes(">", vor: pos) ?? -1) {
            pos = naechstes(">", ab: pos).map { $0 + 1 } ?? laenge
        }

        let zeilenAnfang = (letztes("\n", vor: pos) ?? -1) + 1
        let zeilenEnde = naechstes("\n", ab: pos) ?? laenge
        func einzug(ab anfang: Int) -> String {
            var e = ""
            var i = anfang
            while i < laenge, let z = UnicodeScalar(text.character(at: i)), z == " " || z == "\t" {
                e.append(Character(z)); i += 1
            }
            return e
        }
        func eingerueckt(_ einzug: String) -> String {
            element.split(separator: "\n", omittingEmptySubsequences: false).map { einzug + $0 }.joined(separator: "\n")
        }
        let davor = text.substring(with: NSRange(location: zeilenAnfang, length: pos - zeilenAnfang))

        if davor.allSatisfy({ $0 == " " || $0 == "\t" }) && pos < zeilenEnde {
            // Am Zeilenanfang: vor der Zeile einfügen, mit ihrem Einzug.
            let neu = eingerueckt(einzug(ab: zeilenAnfang))
            let ergebnis = text.replacingCharacters(in: NSRange(location: zeilenAnfang, length: 0), with: neu + "\n")
            return Ergebnis(html: ergebnis, cursor: zeilenAnfang + (neu as NSString).length)
        }
        // Sonst hinter der Zeile, eingerückt wie sie oder wie die folgende Zeile, falls diese tiefer liegt.
        let hier = einzug(ab: zeilenAnfang)
        let folgende = zeilenEnde < laenge ? einzug(ab: zeilenEnde + 1) : ""
        let neu = "\n" + eingerueckt(folgende.count > hier.count ? folgende : hier)
        let ergebnis = text.replacingCharacters(in: NSRange(location: zeilenEnde, length: 0), with: neu)
        return Ergebnis(html: ergebnis, cursor: zeilenEnde + (neu as NSString).length)
    }
}
