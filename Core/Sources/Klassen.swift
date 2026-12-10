import Foundation

/// Klassen und `data-*`-Attribute in Slides. Die Namen sind englisch, damit sie sich wie gewohntes HTML und CSS lesen.
public enum Klassen {
    /// Frühere Klassennamen → heutige: deutsche Namen und das Vokabular vor ADR 0016. Beim Öffnen eines Decks übernommen.
    static let umbenannt = [
        "ablauf": "flow", "senkrecht": "vertical", "gruppe": "group", "hierarchie": "hierarchy",
        "kasten": "box", "akzent": "", "spalten": "columns", "kacheln": "columns",
        "gedaempft": "muted", "flaeche": "box", "hinweis": "callout",
        // Schlankes Klassensystem (ADR 0016)
        "split-50-50": "columns", "split-33-66": "columns-1-2", "split-66-33": "columns-2-1",
        "tiles": "columns", "surface": "box",
        // Untertitel ergeben sich aus der Struktur (ADR 0022).
        "subtitle": "",
        // Hervorheben mit <mark> statt Klasse (ADR 0024); hervorgehobene Einträge übernimmt `mitMarkierung`.
        "accent": "",
    ]

    /// Alle Spalten-Klassen (ADR 0024) als CSS-Selektor.
    public static let spaltenSelektor = ":is(.columns, .columns-2-1, .columns-1-2)"
    /// Alle Klassen für Kästen aus Listen: Ablauf und Gruppe (ADR 0024).
    public static let kastenListenSelektor = ":is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid)"
    static let spaltenKlassen: Set<String> = ["columns", "columns-2-1", "columns-1-2"]

    /// Frühere deutsche Attributnamen → englische.
    static let umbenannteAttribute = ["data-schritte": "data-steps"]

    /// Benennt frühere Klassen und Attribute um – nur in echten Tags, nie in Text oder maskiertem Code.
    /// Eigene Klassen bleiben unverändert.
    static func migriert(_ html: String) -> String {
        let html = ohneCalloutBezeichnung(mitMarkierung(mitGroessenstufen(html)))
        guard html.contains("class=") || html.contains("data-schritte") || html.contains("role=\"presentation\"") else { return html }
        return html.replacing(/<[a-zA-Z][^<>]*>/) { tag in
            var neu = String(tag.0)
            // Überflüssig: <img alt=""> hat nach HTML bereits die Rolle presentation.
            if neu.hasPrefix("<img"), neu.contains(#" alt="""#) {
                neu = neu.replacingOccurrences(of: #" role="presentation""#, with: "")
            }
            for (alt, ersatz) in umbenannteAttribute {
                neu = neu.replacing(Regex<Substring>(verbatim: " \(alt)="), with: " \(ersatz)=")
            }
            return neu.replacing(/(\s+)class=(["'])([^"']*)\2/) { treffer in
                // Umbenennen; eine Klasse mit leerem Ersatz fällt weg (z. B. `subtitle`, ADR 0022).
                var teile = treffer.3.split(separator: " ", omittingEmptySubsequences: false).compactMap { teil -> String? in
                    let ersatz = umbenannt[String(teil)] ?? String(teil)
                    return ersatz.isEmpty && !teil.isEmpty ? nil : ersatz
                }
                // callout + Variante → eine Klasse an der Stelle von callout (ADR 0023).
                if let callout = teile.firstIndex(of: "callout"),
                   let variante = teile.firstIndex(where: { ["info", "success", "warning", "error"].contains($0) }) {
                    teile[callout] = "callout-\(teile[variante])"
                    teile.remove(at: variante)
                }
                // Eine Klasse je Variante (ADR 0024).
                if let spalten = teile.firstIndex(of: "columns"),
                   let anteil = teile.firstIndex(where: { $0 == "wide-left" || $0 == "wide-right" }) {
                    teile[spalten] = teile[anteil] == "wide-left" ? "columns-2-1" : "columns-1-2"
                    teile.remove(at: anteil)
                }
                if let ablauf = teile.firstIndex(of: "flow") {
                    if let senkrecht = teile.firstIndex(of: "vertical") {
                        teile[ablauf] = "flow-vertical"
                        teile.remove(at: senkrecht)
                    } else {
                        teile[ablauf] = "flow-horizontal"
                    }
                }
                if let gruppe = teile.firstIndex(of: "group") { teile[gruppe] = "group-horizontal" }
                let klassen = teile.joined(separator: " ")
                // Ist nichts übrig, verschwindet das Attribut ganz.
                if klassen.trimmingCharacters(in: .whitespaces).isEmpty && !treffer.3.isEmpty { return "" }
                return "\(treffer.1)class=\(treffer.2)\(klassen)\(treffer.2)"
            }
        }
    }

    /// Frühere sichtbare Bezeichnung am Anfang eines Callouts (`<strong>Warnung:</strong>`) entfällt – die App setzt sie
    /// mit dem Symbol davor (ADR 0026). Nur eine Bezeichnung der eigenen Variante, auf Deutsch oder Englisch.
    /// Läuft nach der Umbenennung der Klassen, damit auch `callout warning` erkannt wird.
    static func ohneCalloutBezeichnung(_ html: String) -> String {
        guard html.contains("callout") else { return html }
        let mitKlassen = html.contains("callout-") ? html : html
        return mitKlassen.replacing(/(<[a-zA-Z][^<>]*\bclass=(["'])(?:[^"']*\s)?(callout-(?:info|success|warning|error)|callout(?:\s[^"']*)?\s(?:info|success|warning|error)|(?:info|success|warning|error)\s(?:[^"']*\s)?callout)(?:\s[^"']*)?\2[^<>]*>\s*(?:<p\b[^<>]*>)?\s*)<(strong|b)>\s*([^<]*?)\s*:?\s*<\/\4>\s*/) { treffer in
            let klassen = String(treffer.3)
            let variante = CalloutVariante.allCases.first { klassen.contains($0.rawValue) }
            let name = String(treffer.5).trimmingCharacters(in: CharacterSet(charactersIn: ": ")).lowercased()
            guard let variante, CalloutVariante.bekannteBezeichnungen[variante]?.contains(where: { $0.lowercased() == name }) == true
            else { return String(treffer.0) }
            return String(treffer.1)
        }
    }

    /// Früher hervorgehobene Einträge (`<li class="accent">`) → Text in `<mark>` (ADR 0024). Die Klasse selbst
    /// entfernt danach die Umbenennung. Nur Text kommt in `<mark>`; bei Absätzen o. Ä. entfällt die Hervorhebung.
    static func mitMarkierung(_ html: String) -> String {
        guard html.contains("accent") || html.contains("akzent") else { return html }
        return html.replacing(/(<li\b[^<>]*>)(.*?)(?=<ul\b|<ol\b|<\/li>|<li\b|$)/.dotMatchesNewlines()) { treffer in
            let (tag, inhalt) = (String(treffer.1), String(treffer.2))
            guard let klassen = tag.firstMatch(of: /\sclass=(["'])([^"']*)\1/)?.2,
                  klassen.split(separator: " ").contains(where: { $0 == "accent" || $0 == "akzent" }),
                  inhalt.firstMatch(of: /<(p|div|h[1-6]|pre|table|blockquote|figure|dl|hr)\b/) == nil
            else { return String(treffer.0) }
            let text = inhalt.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, let bereich = inhalt.range(of: text) else { return String(treffer.0) }
            return tag + inhalt.replacingCharacters(in: bereich, with: "<mark>\(text)</mark>")
        }
    }

    /// Frühere Größen-Tokens (`--size-h1` …) → Größenstufen (ADR 0018): nur in Tags und `<style>`, nie in Text oder Code.
    static func mitGroessenstufen(_ html: String) -> String {
        guard html.contains("--size-") else { return html }
        func ersetze(_ teil: String) -> String {
            Groessenstufe.fruehereTokens.reduce(teil) { ergebnis, paar in
                ergebnis.replacing(Regex<Substring>(verbatim: paar.key), with: paar.value)
            }
        }
        return html.replacing(/<style\b[^>]*>.*?<\/style>|<[a-zA-Z][^<>]*>/.dotMatchesNewlines()) { ersetze(String($0.0)) }
    }
}

// MARK: - Vorschläge im HTML-Editor

/// Eine Klasse für die Vorschlagsliste: Name, Gruppe und was sie bewirkt (beides in der App-Sprache).
public struct KlassenEintrag: Equatable, Sendable {
    public let name: String
    public let gruppe: String
    public let beschreibung: String
    /// Die Token-Gruppe im Theme-Editor, die diese Klasse gestaltet – für ein gemeinsames Symbol.
    public let tokenGruppe: TokenGruppe
    /// Kurzes HTML-Beispiel für die Klassen-Referenz, Text in der App-Sprache.
    public let beispiel: String
}

extension Klassen {
    /// Alle Klassen, die Slides verwenden (ADR 0016, 0018, 0019) – nach Gruppen geordnet. Die Hüllen der Folienart
    /// (`title-slide`, `section`, `statement`) gehören nicht dazu; sie setzt die App selbst.
    public static var katalog: [KlassenEintrag] {
        let anordnung = "Anordnung", flaechen = "Flächen", bausteine = "Bausteine", text = "Text", groessen = "Größen"
        let tokenGruppen: [String: TokenGruppe] = [anordnung: .abstaende, flaechen: .kaesten, bausteine: .kaesten,
                                                   text: .schrift, groessen: .groessen]
        var eintraege: [(String, String, String)] = [
            ("columns", anordnung, "Inhalt in gleich breiten Spalten nebeneinander; bricht bei wenig Platz um. Jedes direkte Kind ist eine Spalte."),
            ("columns-2-1", anordnung, "Zwei Spalten im Verhältnis 2 zu 1, die linke doppelt so breit. Jedes direkte Kind ist eine Spalte."),
            ("columns-1-2", anordnung, "Zwei Spalten im Verhältnis 1 zu 2, die rechte doppelt so breit. Jedes direkte Kind ist eine Spalte."),
            ("push-bottom", anordnung, "Schiebt das Element und alles danach an den unteren Rand der Folie oder Spalte. Nur die Optik, die Lesereihenfolge bleibt. An der <caption>: Beschriftung unter der Tabelle."),
            ("push-right", anordnung, "Schiebt das Element an den rechten Rand, mit push-bottom unten rechts; es wird so breit wie sein Inhalt. An der <caption>: Beschriftung rechts."),
            ("push-left", anordnung, "Schiebt das Element an den linken Rand; es wird so breit wie sein Inhalt. An der <caption>: Beschriftung links (der Standard)."),
            ("push-center", anordnung, "Schiebt das Element waagerecht in die Mitte; es wird so breit wie sein Inhalt. An der <caption>: Beschriftung mittig."),
            ("push-middle", anordnung, "Setzt das Element in die senkrechte Mitte des Raums unter dem Titel, zum Beispiel einen Ablauf samt Text in einem <div>. Nur die Optik, die Lesereihenfolge bleibt."),
            ("box", flaechen, "Kasten mit Fläche, Rahmen und Rundung aus dem Theme, zum Hervorheben oder Gruppieren."),
            ("callout-info", flaechen, "Zusatzinformation, die hilft, aber nicht nötig ist. Alle Callouts haben ein Symbol; die App nennt die Variante auch Screenreadern."),
            ("callout-success", flaechen, "Bestätigt, dass etwas gelungen ist."),
            ("callout-warning", flaechen, "Macht auf etwas aufmerksam, das man beachten sollte."),
            ("callout-error", flaechen, "Zeigt, was nicht geht oder schiefgelaufen ist."),
            ("flow-horizontal", bausteine, "Schritte als Kästen mit Pfeilen nebeneinander, an <ol>. <mark> um den ganzen Text eines Eintrags hebt den Kasten hervor."),
            ("flow-vertical", bausteine, "Schritte als Kästen mit Pfeilen untereinander, an <ol>. <mark> um den ganzen Text eines Eintrags hebt den Kasten hervor."),
            ("group-horizontal", bausteine, "Kästen nebeneinander ohne Pfeile, an <ul>."),
            ("group-vertical", bausteine, "Kästen untereinander ohne Pfeile, an <ul>."),
            ("hierarchy", bausteine, "Baum an <ul>: Jede Unterliste ist eine Ebene."),
            ("cycle", bausteine, "Schritte als Kästen mit Pfeilen nebeneinander und einem Pfeil vom letzten Schritt zurück zum ersten, an <ol>."),
            ("pyramid", bausteine, "Ebenen als Kästen, die nach unten breiter werden, an <ol>: der erste Eintrag ist die Spitze."),
            ("matrix", bausteine, "Tabelle als 2×2-Raster aus Kästen; die Kopfzellen benennen die beiden Achsen."),
            ("comparison", bausteine, "Tabelle mit gleich breiten Spalten, die Optionen nach denselben Kriterien nebeneinanderstellt."),
            ("chart-bar", bausteine, "Balkendiagramm aus einer Tabelle mit <caption>, Kopfzellen und einer Zahl je Zelle. Die Tabelle bleibt für Screenreader, das SVG zeichnet die App."),
            ("chart-bar-horizontal", bausteine, "Waagerechtes Balkendiagramm aus einer Tabelle mit <caption>, Kopfzellen und einer Zahl je Zelle. Die Tabelle bleibt für Screenreader."),
            ("chart-bar-stacked", bausteine, "Gestapeltes Balkendiagramm aus einer Tabelle mit <caption>, Kopfzellen und einer Zahl je Zelle; alle Werte ab null. Die Tabelle bleibt für Screenreader."),
            ("chart-donut", bausteine, "Donutdiagramm aus einer Tabelle mit <caption>, Kopfzellen und einer Spalte; höchstens sechs Teile über null. Die Tabelle bleibt für Screenreader."),
            ("muted", text, "Nebentext für Quellen und Anmerkungen, in gedämpfter Farbe mit geprüftem Kontrast."),
            ("visually-hidden", text, "Nur für Screenreader, nicht sichtbar – z. B. ein unsichtbarer Folientitel; bleibt in Folienliste und Textfassung."),
        ]
        let eintragGroesse = Groessenstufe.allCases.map { ($0.klasse, groessen, "") }
        eintraege += eintragGroesse
        return eintraege.map { name, gruppe, beschreibung in
            let text = beschreibung.isEmpty
                ? L("Schrift in Stufe \(Groessenstufe.allCases.first { $0.klasse == name }?.anzeige ?? "") der Typo-Skala; ändert nur das Aussehen, nie die Struktur.")
                : Lokalisierung.anzeige(beschreibung)
            return KlassenEintrag(name: name, gruppe: Lokalisierung.anzeige(gruppe), beschreibung: text,
                                  tokenGruppe: tokenGruppen[gruppe] ?? .kaesten, beispiel: beispiel(fuer: name))
        }
    }

    /// Beispiel-HTML einer Klasse; die Texte folgen der App-Sprache.
    static func beispiel(fuer name: String) -> String {
        func w(_ text: String) -> String { Lokalisierung.anzeige(text) }
        func spalten(_ klasse: String) -> String {
            "<div class=\"\(klasse)\">\n  <div>\n    <p>\(w("Linke Spalte"))</p>\n  </div>\n  <div>\n    <p>\(w("Rechte Spalte"))</p>\n  </div>\n</div>"
        }
        func schritte(_ klasse: String) -> String {
            "<ol class=\"\(klasse)\">\n  <li>\(w("Erster Schritt"))</li>\n  <li>\(w("Zweiter Schritt"))</li>\n  <li>\(w("Dritter Schritt"))</li>\n</ol>"
        }
        func hinweis(_ variante: CalloutVariante) -> String {
            "<div class=\"callout-\(variante.rawValue)\">\n  <p>\(w("Text des Hinweises"))</p>\n</div>"
        }
        if let stufe = Groessenstufe.allCases.first(where: { $0.klasse == name }) {
            return "<p class=\"\(name)\">\(L("Größe \(stufe.anzeige)"))</p>"
        }
        switch name {
        case "columns", "columns-2-1", "columns-1-2":
            return spalten(name)
        case "push-bottom", "push-right", "push-left", "push-center", "push-middle":
            return "<p class=\"\(name) muted\">\(w("Quelle: Beispielstudie"))</p>"
        case "box":
            return "<div class=\"box\">\n  <p>\(w("Inhalt des Kastens"))</p>\n</div>"
        case "callout-info": return hinweis(.info)
        case "callout-success": return hinweis(.erfolg)
        case "callout-warning": return hinweis(.warnung)
        case "callout-error": return hinweis(.fehler)
        case "flow-horizontal":
            return "<ol class=\"flow-horizontal\">\n  <li>\(w("Erster Schritt"))</li>\n  <li><mark>\(w("Zweiter Schritt"))</mark></li>\n  <li>\(w("Dritter Schritt"))</li>\n</ol>"
        case "flow-vertical": return schritte("flow-vertical")
        case "group-horizontal", "group-vertical":
            return "<ul class=\"\(name)\">\n  <li>\(w("Erstes"))</li>\n  <li>\(w("Zweites"))</li>\n  <li>\(w("Drittes"))</li>\n</ul>"
        case "hierarchy":
            return "<ul class=\"hierarchy\">\n  <li>\(w("Oben"))\n    <ul>\n      <li>\(w("Links"))</li>\n      <li>\(w("Rechts"))</li>\n    </ul>\n  </li>\n</ul>"
        case "cycle", "pyramid":
            return "<ol class=\"\(name)\">\n  <li>\(w("Erster Schritt"))</li>\n  <li><mark>\(w("Zweiter Schritt"))</mark></li>\n  <li>\(w("Dritter Schritt"))</li>\n</ol>"
        case "matrix":
            return "<table class=\"matrix\">\n  <caption>\(w("Aufwand und Nutzen"))</caption>\n  <tr>\n    <td></td>\n    <th scope=\"col\">\(w("Wenig Aufwand"))</th>\n    <th scope=\"col\">\(w("Viel Aufwand"))</th>\n  </tr>\n  <tr>\n    <th scope=\"row\">\(w("Hoher Nutzen"))</th>\n    <td>\(w("Sofort umsetzen"))</td>\n    <td>\(w("Planen"))</td>\n  </tr>\n  <tr>\n    <th scope=\"row\">\(w("Geringer Nutzen"))</th>\n    <td>\(w("Nebenbei"))</td>\n    <td>\(w("Vermeiden"))</td>\n  </tr>\n</table>"
        case "comparison":
            return "<table class=\"comparison\">\n  <caption>\(w("Optionen im Vergleich"))</caption>\n  <tr>\n    <td></td>\n    <th scope=\"col\">\(w("Option A"))</th>\n    <th scope=\"col\">\(w("Option B"))</th>\n  </tr>\n  <tr>\n    <th scope=\"row\">\(w("Erstes Kriterium"))</th>\n    <td>\(w("Wert"))</td>\n    <td>\(w("Wert"))</td>\n  </tr>\n</table>"
        case "chart-bar", "chart-bar-horizontal", "chart-bar-stacked", "chart-donut":
            let zweiSpalten = name == "chart-bar-stacked"
            return "<table class=\"\(name)\">\n  <caption>\(w("Umsatz je Quartal"))</caption>\n  <tr>\n    <td></td>\n    <th scope=\"col\">\(w("Web"))</th>\n"
                + (zweiSpalten ? "    <th scope=\"col\">\(w("App"))</th>\n" : "") + "  </tr>\n"
                + ["Q1": (30, 12), "Q2": (50, 20), "Q3": (38, 31)].sorted { $0.key < $1.key }.map { zeile, wert in
                    "  <tr>\n    <th scope=\"row\">\(zeile)</th>\n    <td>\(wert.0)</td>\n" + (zweiSpalten ? "    <td>\(wert.1)</td>\n" : "") + "  </tr>\n"
                }.joined() + "</table>"
        case "muted":
            return "<p class=\"muted\">\(w("Nebentext, z. B. eine Quelle"))</p>"
        case "visually-hidden":
            return "<h2 class=\"visually-hidden\">\(w("Unsichtbarer Titel"))</h2>\n<p>\(w("Nur der Inhalt ist zu sehen."))</p>"
        default:
            return "<p class=\"\(name)\">\(name)</p>"
        }
    }

    /// Folie für die Vorschau eines Beispiels: mit dem Klassennamen als Titel, falls das Beispiel keinen hat.
    public static func beispielfolie(_ eintrag: KlassenEintrag) -> Slide {
        let html = eintrag.beispiel.contains("<h2") ? eintrag.beispiel : "<h2>\(eintrag.name)</h2>\n" + eintrag.beispiel
        return Slide(id: "beispiel-\(eintrag.name)", html: html)
    }

    /// Vorschläge an der Cursorstelle: nur im Wert eines `class`-Attributs eines Tags. `bereich` ist das bisher
    /// getippte Wort (wird beim Übernehmen ersetzt); Klassen, die schon im Attribut stehen, fehlen.
    /// - Parameter automatisch: beim Tippen – dann erst, wenn das aktuelle Wort mindestens ein Zeichen hat
    ///   (`class="a "` zeigt nichts, `class="a b"` schon). Von Hand (⌥Esc) auch ohne.
    public static func vorschlaege(in text: String, cursor: Int, automatisch: Bool = false) -> (bereich: NSRange, eintraege: [KlassenEintrag])? {
        let s = text as NSString
        guard cursor <= s.length else { return nil }
        // Nur ein Fenster vor dem Cursor ansehen: Ein Tag ist nie so lang, und jeder Tastendruck bleibt billig.
        let fenster = max(0, cursor - 4000)
        let davor = s.substring(with: NSRange(location: fenster, length: cursor - fenster)) as NSString
        let auf = davor.range(of: "<", options: .backwards).location
        guard auf != NSNotFound, davor.range(of: ">", options: .backwards).location == NSNotFound
                || davor.range(of: ">", options: .backwards).location < auf else { return nil }
        let tag = davor.substring(from: auf)
        guard let treffer = tag.firstMatch(of: /\sclass\s*=\s*(["'])([^"'<>]*)$/) else { return nil }
        let anfuehrung = treffer.1.first!
        let wertDavor = String(treffer.2)
        let praefix = String(wertDavor.split(separator: " ", omittingEmptySubsequences: false).last ?? "")
        if automatisch && praefix.isEmpty { return nil }
        // Rest des Attributs bis zum schließenden Anführungszeichen.
        let danach = s.substring(from: cursor)
        let wertDanach = String(danach.prefix { $0 != anfuehrung && $0 != ">" })
        let vorhanden = Set((wertDavor.dropLast(praefix.count) + " " + wertDanach).split(separator: " ").map(String.init))
        let bereich = NSRange(location: cursor - (praefix as NSString).length, length: (praefix as NSString).length)
        let klein = praefix.lowercased()
        let eintraege = katalog.filter { $0.name.hasPrefix(klein) && !vorhanden.contains($0.name) }
        return (bereich, eintraege)
    }

    // MARK: Abstrakte Vorschau

    /// Schema einer Klasse für die Klassen-Referenz: Flächen einer Folie, deren Lage und Art zeigen, was die Klasse tut
    /// (ADR 0051). `nil` für Namen, die nicht im Katalog stehen.
    public static func schema(fuer name: String) -> KlassenSchema? {
        typealias F = KlassenSchema.Flaeche
        func f(_ x: Double, _ y: Double, _ b: Double, _ h: Double, _ art: KlassenSchema.Art, _ form: KlassenSchema.Form = .rechteck) -> F {
            F(x: x, y: y, breite: b, hoehe: h, art: art, form: form)
        }
        // Titel oben in jeder Folie gleich, grau zum Einordnen.
        let titel = [f(0.08, 0.10, 0.40, 0.06, .inhalt)]
        let text = titel + [f(0.08, 0.24, 0.70, 0.05, .inhalt)]
        func spalten(_ links: Double, _ rechts: Double) -> [F] {
            titel + [f(0.08, 0.26, links, 0.60, .betont), f(0.92 - rechts, 0.26, rechts, 0.60, .betont)]
        }
        func schieben(x: Double, mitZiel: Bool = false) -> [F] {
            text + (mitZiel ? [f(0.08, 0.62, 0.84, 0.28, .ziel)] : []) + [f(x, mitZiel ? 0.72 : 0.62, 0.40, mitZiel ? 0.08 : 0.10, .betont)]
        }
        func kaesten(waagerecht: Bool, pfeile: Bool) -> [F] {
            var flaechen = titel
            for i in 0..<3 {
                let o = Double(i)
                flaechen.append(waagerecht ? f(0.08 + 0.30 * o, 0.38, 0.24, 0.26, .kasten) : f(0.25, 0.24 + 0.24 * o, 0.50, 0.16, .kasten))
                if pfeile && i < 2 {
                    flaechen.append(waagerecht ? f(0.33 + 0.30 * o, 0.51, 0.04, 0, .strich, .pfeil) : f(0.50, 0.40 + 0.24 * o, 0, 0.07, .strich, .pfeil))
                }
            }
            return flaechen
        }
        func hinweis(_ ton: KlassenSchema.Ton) -> [F] {
            titel + [f(0.08, 0.28, 0.84, 0.40, .hinweis(ton)), f(0.08, 0.28, 0.025, 0.40, .streifen(ton)),
                     f(0.14, 0.36, 0.06, 0.107, .streifen(ton), .kreis), f(0.25, 0.38, 0.50, 0.05, .inhalt), f(0.25, 0.50, 0.40, 0.04, .inhalt)]
        }
        func diagramm(waagerecht: Bool, gestapelt: Bool) -> [F] {
            var flaechen = titel
            if waagerecht {
                flaechen.append(f(0.20, 0.24, 0, 0.58, .strich, .linie))
                for (i, w) in [0.30, 0.50, 0.38, 0.58].enumerated() { flaechen.append(f(0.20, 0.28 + 0.14 * Double(i), w, 0.09, .betont)) }
            } else {
                flaechen.append(f(0.10, 0.80, 0.80, 0, .strich, .linie))
                for (i, h) in [0.30, 0.46, 0.36, 0.56].enumerated() {
                    let x = 0.16 + 0.18 * Double(i)
                    if gestapelt {
                        flaechen += [f(x, 0.80 - h, 0.12, h * 0.55, .inhalt), f(x, 0.80 - h * 0.45, 0.12, h * 0.45, .betont)]
                    } else {
                        flaechen.append(f(x, 0.80 - h, 0.12, h, .betont))
                    }
                }
            }
            return flaechen
        }
        func groesse(_ hoehe: Double) -> [F] {
            [f(0.08, 0.10, 0.40, 0.04, .inhalt), f(0.08, 0.26, min(0.84, 0.16 + hoehe * 2.6), hoehe, .betont),
             f(0.08, 0.26 + hoehe + 0.06, 0.60, 0.04, .inhalt)]
        }
        let groessen: [String: Double] = ["size-sm": 0.04, "size-md": 0.055, "size-lg": 0.075, "size-xl": 0.10,
                                          "size-2xl": 0.13, "size-3xl": 0.17, "size-4xl": 0.22]
        let flaechen: [F]
        switch name {
        case "columns": flaechen = spalten(0.40, 0.40)
        case "columns-2-1": flaechen = spalten(0.56, 0.24)
        case "columns-1-2": flaechen = spalten(0.24, 0.56)
        case "push-bottom": flaechen = schieben(x: 0.08, mitZiel: true)
        case "push-left": flaechen = schieben(x: 0.08)
        case "push-center": flaechen = schieben(x: 0.30)
        case "push-middle": flaechen = titel + [f(0.08, 0.50, 0.84, 0.20, .betont)]
        case "push-right": flaechen = schieben(x: 0.52)
        case "box":
            flaechen = titel + [f(0.08, 0.28, 0.84, 0.52, .kasten), f(0.12, 0.36, 0.50, 0.05, .inhalt),
                                f(0.12, 0.46, 0.70, 0.04, .inhalt), f(0.12, 0.55, 0.60, 0.04, .inhalt)]
        case "callout-info": flaechen = hinweis(.info)
        case "callout-success": flaechen = hinweis(.erfolg)
        case "callout-warning": flaechen = hinweis(.warnung)
        case "callout-error": flaechen = hinweis(.fehler)
        case "flow-horizontal": flaechen = kaesten(waagerecht: true, pfeile: true)
        case "flow-vertical": flaechen = kaesten(waagerecht: false, pfeile: true)
        case "group-horizontal": flaechen = kaesten(waagerecht: true, pfeile: false)
        case "group-vertical": flaechen = kaesten(waagerecht: false, pfeile: false)
        case "hierarchy":
            flaechen = titel + [f(0.36, 0.24, 0.28, 0.14, .kasten), f(0.12, 0.58, 0.28, 0.14, .kasten), f(0.60, 0.58, 0.28, 0.14, .kasten),
                                f(0.50, 0.38, 0, 0.10, .strich, .linie), f(0.26, 0.48, 0.48, 0, .strich, .linie),
                                f(0.26, 0.48, 0, 0.10, .strich, .linie), f(0.74, 0.48, 0, 0.10, .strich, .linie)]
        case "cycle":
            flaechen = titel + [f(0.08, 0.26, 0.24, 0.22, .kasten), f(0.38, 0.26, 0.24, 0.22, .kasten), f(0.68, 0.26, 0.24, 0.22, .kasten),
                                f(0.33, 0.37, 0.04, 0, .strich, .pfeil), f(0.63, 0.37, 0.04, 0, .strich, .pfeil),
                                f(0.80, 0.48, 0, 0.14, .strich, .linie), f(0.80, 0.62, -0.60, 0, .strich, .linie), f(0.20, 0.62, 0, -0.14, .strich, .pfeil)]
        case "pyramid":
            flaechen = titel + [f(0.38, 0.26, 0.24, 0.18, .kasten), f(0.26, 0.48, 0.48, 0.18, .kasten), f(0.14, 0.70, 0.72, 0.18, .kasten)]
        case "matrix":
            flaechen = titel + [f(0.40, 0.26, 0.24, 0.10, .betont), f(0.68, 0.26, 0.24, 0.10, .betont),
                                f(0.08, 0.40, 0.28, 0.18, .betont), f(0.08, 0.62, 0.28, 0.18, .betont),
                                f(0.40, 0.40, 0.24, 0.18, .kasten), f(0.68, 0.40, 0.24, 0.18, .kasten),
                                f(0.40, 0.62, 0.24, 0.18, .kasten), f(0.68, 0.62, 0.24, 0.18, .kasten)]
        case "comparison":
            var tabelle = titel + [f(0.36, 0.26, 0.26, 0.10, .betont), f(0.66, 0.26, 0.26, 0.10, .betont)]
            for zeile in 0..<3 {
                let y = 0.40 + 0.16 * Double(zeile)
                tabelle += [f(0.08, y, 0.24, 0.12, .betont), f(0.36, y, 0.26, 0.12, .kasten), f(0.66, y, 0.26, 0.12, .kasten)]
            }
            flaechen = tabelle
        case "chart-bar": flaechen = diagramm(waagerecht: false, gestapelt: false)
        case "chart-bar-horizontal": flaechen = diagramm(waagerecht: true, gestapelt: false)
        case "chart-bar-stacked": flaechen = diagramm(waagerecht: false, gestapelt: true)
        case "chart-donut":
            flaechen = titel + [f(0.30, 0.24, 0.20, 0.356, .betont, .ring(von: 0, bis: 0.5)), f(0.30, 0.24, 0.20, 0.356, .inhalt, .ring(von: 0.5, bis: 0.8)),
                                f(0.30, 0.24, 0.20, 0.356, .gedaempft, .ring(von: 0.8, bis: 1)),
                                f(0.58, 0.32, 0.20, 0.04, .betont), f(0.58, 0.44, 0.16, 0.04, .inhalt), f(0.58, 0.56, 0.12, 0.04, .gedaempft)]
        case "muted":
            flaechen = titel + [f(0.08, 0.30, 0.70, 0.05, .inhalt), f(0.08, 0.42, 0.70, 0.05, .gedaempft), f(0.07, 0.405, 0.72, 0.08, .ziel),
                                f(0.08, 0.54, 0.60, 0.05, .inhalt)]
        case "visually-hidden":
            flaechen = titel + [f(0.08, 0.30, 0.70, 0.05, .inhalt), f(0.08, 0.42, 0.50, 0.08, .unsichtbar), f(0.08, 0.58, 0.60, 0.05, .inhalt)]
        default:
            guard let hoehe = groessen[name] else { return nil }
            flaechen = groesse(hoehe)
        }
        return KlassenSchema(flaechen: flaechen)
    }
}

/// Abstrakte Vorschau einer Klasse: Flächen in Anteilen der Folie (0 bis 1).
public struct KlassenSchema: Equatable, Sendable {
    public enum Ton: Equatable, Sendable { case info, erfolg, warnung, fehler }

    public enum Art: Equatable, Sendable {
        /// Titel, Text: zum Einordnen, grau.
        case inhalt
        /// Blasser als Text: Nebentext, Diagrammteile.
        case gedaempft
        /// Das Element, das die Klasse bewegt oder teilt: in Akzentfarbe.
        case betont
        /// Kasten mit Rahmen.
        case kasten
        /// Der Bereich, in dem etwas landet, oder eine Hervorhebung: gestrichelter Rahmen.
        case ziel
        /// Getönte Fläche und Streifen eines Hinweises in der Farbe seiner Variante.
        case hinweis(Ton)
        case streifen(Ton)
        /// Linien und Pfeile.
        case strich
        /// Für Screenreader da, nicht sichtbar: gestrichelt mit durchgestrichenem Auge.
        case unsichtbar

        /// Was die Klasse bewirkt, im Unterschied zum bloßen Einordnen (Titel, Text, Achsen).
        public var hervorgehoben: Bool {
            switch self {
            case .inhalt, .strich: false
            default: true
            }
        }
    }

    public enum Form: Equatable, Sendable {
        case rechteck, kreis
        /// Ringstück eines Donuts von … bis … (Umdrehungen, 0 = oben).
        case ring(von: Double, bis: Double)
        /// Linie bzw. Pfeil von (x, y) um (breite, hoehe) – eines davon darf null oder negativ sein.
        case linie, pfeil
    }

    public struct Flaeche: Equatable, Sendable {
        public let x: Double, y: Double, breite: Double, hoehe: Double
        public let art: Art
        public let form: Form

        init(x: Double, y: Double, breite: Double, hoehe: Double, art: Art, form: Form = .rechteck) {
            self.x = x; self.y = y; self.breite = breite; self.hoehe = hoehe; self.art = art; self.form = form
        }
    }

    public let flaechen: [Flaeche]
}
