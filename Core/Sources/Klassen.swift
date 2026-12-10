import Foundation

/// Classes and `data-*` attributes in slides. The names are English so that they read like familiar HTML and CSS.
public enum Classes {
    /// Earlier class names → current ones: the vocabulary before ADR 0016. Applied when opening a deck.
    static let renamed = [
        // Lean class system (ADR 0016)
        "split-50-50": "columns", "split-33-66": "columns-1-2", "split-66-33": "columns-2-1",
        "tiles": "columns", "surface": "box",
        // Subtitles result from the structure (ADR 0022).
        "subtitle": "",
        // Highlighting with <mark> instead of a class (ADR 0024); highlighted entries are taken over by `mitMarkierung`.
        "accent": "",
    ]

    /// All column classes (ADR 0024) as a CSS selector.
    public static let columnsSelector = ":is(.columns, .columns-2-1, .columns-1-2)"
    /// All classes for boxes from lists: flow and group (ADR 0024).
    public static let boxListenSelector = ":is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid)"
    static let columnsClasses: Set<String> = ["columns", "columns-2-1", "columns-1-2"]

    /// Earlier German attribute names → English ones.
    static let renamedAttribute: [String: String] = [:]

    /// Renames earlier classes and attributes – only in real tags, never in text or escaped code.
    /// Own classes remain unchanged.
    static func migrated(_ html: String) -> String {
        let html = withoutCalloutLabel(withMarker(withSizeSteps(html)))
        guard html.contains("class=") || html.contains("data-steps") || html.contains("role=\"presentation\"") else { return html }
        return html.replacing(/<[a-zA-Z][^<>]*>/) { tag in
            var new = String(tag.0)
            // Redundant: <img alt=""> already has the role presentation per HTML.
            if new.hasPrefix("<img"), new.contains(#" alt="""#) {
                new = new.replacingOccurrences(of: #" role="presentation""#, with: "")
            }
            for (alt, replacement) in renamedAttribute {
                new = new.replacing(Regex<Substring>(verbatim: " \(alt)="), with: " \(replacement)=")
            }
            return new.replacing(/(\s+)class=(["'])([^"']*)\2/) { hits in
                // Rename; a class with an empty replacement is dropped (e.g. `subtitle`, ADR 0022).
                var parts = hits.3.split(separator: " ", omittingEmptySubsequences: false).compactMap { part -> String? in
                    let replacement = renamed[String(part)] ?? String(part)
                    return replacement.isEmpty && !part.isEmpty ? nil : replacement
                }
                // callout + variant → one class in place of callout (ADR 0023).
                if let callout = parts.firstIndex(of: "callout"),
                   let variant = parts.firstIndex(where: { ["info", "success", "warning", "error"].contains($0) }) {
                    parts[callout] = "callout-\(parts[variant])"
                    parts.remove(at: variant)
                }
                // One class per variant (ADR 0024).
                if let columns = parts.firstIndex(of: "columns"),
                   let share = parts.firstIndex(where: { $0 == "wide-left" || $0 == "wide-right" }) {
                    parts[columns] = parts[share] == "wide-left" ? "columns-2-1" : "columns-1-2"
                    parts.remove(at: share)
                }
                if let flow = parts.firstIndex(of: "flow") {
                    if let vertical = parts.firstIndex(of: "vertical") {
                        parts[flow] = "flow-vertical"
                        parts.remove(at: vertical)
                    } else {
                        parts[flow] = "flow-horizontal"
                    }
                }
                if let group = parts.firstIndex(of: "group") { parts[group] = "group-horizontal" }
                let classes = parts.joined(separator: " ")
                // If nothing is left, the attribute disappears entirely.
                if classes.trimmingCharacters(in: .whitespaces).isEmpty && !hits.3.isEmpty { return "" }
                return "\(hits.1)class=\(hits.2)\(classes)\(hits.2)"
            }
        }
    }

    /// Earlier visible label at the start of a callout (`<strong>Warnung:</strong>`) is dropped – the app puts it
    /// in front with the symbol (ADR 0026). Only a label of the callout's own variant, in German or English.
    /// Runs after the renaming of the classes, so that `callout warning` is also recognized.
    static func withoutCalloutLabel(_ html: String) -> String {
        guard html.contains("callout") else { return html }
        let withClasses = html.contains("callout-") ? html : html
        return withClasses.replacing(/(<[a-zA-Z][^<>]*\bclass=(["'])(?:[^"']*\s)?(callout-(?:info|success|warning|error)|callout(?:\s[^"']*)?\s(?:info|success|warning|error)|(?:info|success|warning|error)\s(?:[^"']*\s)?callout)(?:\s[^"']*)?\2[^<>]*>\s*(?:<p\b[^<>]*>)?\s*)<(strong|b)>\s*([^<]*?)\s*:?\s*<\/\4>\s*/) { hits in
            let classes = String(hits.3)
            let variant = CalloutVariant.allCases.first { classes.contains($0.rawValue) }
            let name = String(hits.5).trimmingCharacters(in: CharacterSet(charactersIn: ": ")).lowercased()
            guard let variant, CalloutVariant.knownLabels[variant]?.contains(where: { $0.lowercased() == name }) == true
            else { return String(hits.0) }
            return String(hits.1)
        }
    }

    /// Earlier highlighted entries (`<li class="accent">`) → text in `<mark>` (ADR 0024). The class itself is
    /// removed afterwards by the renaming. Only text goes into `<mark>`; for paragraphs etc. the highlighting is dropped.
    static func withMarker(_ html: String) -> String {
        guard html.contains("accent") || html.contains("accent") else { return html }
        return html.replacing(/(<li\b[^<>]*>)(.*?)(?=<ul\b|<ol\b|<\/li>|<li\b|$)/.dotMatchesNewlines()) { hits in
            let (tag, content) = (String(hits.1), String(hits.2))
            guard let classes = tag.firstMatch(of: /\sclass=(["'])([^"']*)\1/)?.2,
                  classes.split(separator: " ").contains(where: { $0 == "accent" || $0 == "accent" }),
                  content.firstMatch(of: /<(p|div|h[1-6]|pre|table|blockquote|figure|dl|hr)\b/) == nil
            else { return String(hits.0) }
            let text = content.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, let range = content.range(of: text) else { return String(hits.0) }
            return tag + content.replacingCharacters(in: range, with: "<mark>\(text)</mark>")
        }
    }

    /// Earlier size tokens (`--size-h1` …) → size steps (ADR 0018): only in tags and `<style>`, never in text or code.
    static func withSizeSteps(_ html: String) -> String {
        guard html.contains("--size-") else { return html }
        func replace(_ part: String) -> String {
            SizeStep.earlierTokens.reduce(part) { result, pair in
                result.replacing(Regex<Substring>(verbatim: pair.key), with: pair.value)
            }
        }
        return html.replacing(/<style\b[^>]*>.*?<\/style>|<[a-zA-Z][^<>]*>/.dotMatchesNewlines()) { replace(String($0.0)) }
    }
}

// MARK: - Suggestions in the HTML editor

/// A class for the suggestion list: name, group and what it does (both in the app language).
public struct ClassesEntry: Equatable, Sendable {
    public let name: String
    public let group: String
    public let description: String
    /// The token group in the Theme editor that styles this class – for a shared symbol.
    public let tokenGroup: TokenGroup
    /// Short HTML example for the class reference, text in the app language.
    public let example: String
}

extension Classes {
    /// All classes that slides use (ADR 0016, 0018, 0019) – ordered by groups. The wrappers of the Folienart
    /// (`title-slide`, `section`, `statement`) are not included; the app sets them itself.
    public static var catalog: [ClassesEntry] {
        let arrangement = "Anordnung", areas = "Flächen", buildingBlocks = "Bausteine", text = "Text", sizes = "Größen"
        let tokenGroups: [String: TokenGroup] = [arrangement: .spacing, areas: .boxes, buildingBlocks: .boxes,
                                                   text: .font, sizes: .sizes]
        var entries: [(String, String, String)] = [
            ("columns", arrangement, "Inhalt in gleich breiten Spalten nebeneinander; bricht bei wenig Platz um. Jedes direkte Kind ist eine Spalte."),
            ("columns-2-1", arrangement, "Zwei Spalten im Verhältnis 2 zu 1, die linke doppelt so breit. Jedes direkte Kind ist eine Spalte."),
            ("columns-1-2", arrangement, "Zwei Spalten im Verhältnis 1 zu 2, die rechte doppelt so breit. Jedes direkte Kind ist eine Spalte."),
            ("push-bottom", arrangement, "Schiebt das Element und alles danach an den unteren Rand der Folie oder Spalte. Nur die Optik, die Lesereihenfolge bleibt. An der <caption>: Beschriftung unter der Tabelle."),
            ("push-right", arrangement, "Schiebt das Element an den rechten Rand, mit push-bottom unten rechts; es wird so breit wie sein Inhalt. An der <caption>: Beschriftung rechts."),
            ("push-left", arrangement, "Schiebt das Element an den linken Rand; es wird so breit wie sein Inhalt. An der <caption>: Beschriftung links (der Standard)."),
            ("push-center", arrangement, "Schiebt das Element waagerecht in die Mitte; es wird so breit wie sein Inhalt. An der <caption>: Beschriftung mittig."),
            ("push-middle", arrangement, "Setzt das Element in die senkrechte Mitte des Raums unter dem Titel, zum Beispiel einen Ablauf samt Text in einem <div>. Nur die Optik, die Lesereihenfolge bleibt."),
            ("box", areas, "Kasten mit Fläche, Rahmen und Rundung aus dem Theme, zum Hervorheben oder Gruppieren."),
            ("callout-info", areas, "Zusatzinformation, die hilft, aber nicht nötig ist. Alle Callouts haben ein Symbol; die App nennt die Variante auch Screenreadern."),
            ("callout-success", areas, "Bestätigt, dass etwas gelungen ist."),
            ("callout-warning", areas, "Macht auf etwas aufmerksam, das man beachten sollte."),
            ("callout-error", areas, "Zeigt, was nicht geht oder schiefgelaufen ist."),
            ("flow-horizontal", buildingBlocks, "Schritte als Kästen mit Pfeilen nebeneinander, an <ol>. <mark> um den ganzen Text eines Eintrags hebt den Kasten hervor."),
            ("flow-vertical", buildingBlocks, "Schritte als Kästen mit Pfeilen untereinander, an <ol>. <mark> um den ganzen Text eines Eintrags hebt den Kasten hervor."),
            ("group-horizontal", buildingBlocks, "Kästen nebeneinander ohne Pfeile, an <ul>."),
            ("group-vertical", buildingBlocks, "Kästen untereinander ohne Pfeile, an <ul>."),
            ("hierarchy", buildingBlocks, "Baum an <ul>: Jede Unterliste ist eine Ebene."),
            ("cycle", buildingBlocks, "Schritte als Kästen mit Pfeilen nebeneinander und einem Pfeil vom letzten Schritt zurück zum ersten, an <ol>."),
            ("pyramid", buildingBlocks, "Ebenen als Kästen, die nach unten breiter werden, an <ol>: der erste Eintrag ist die Spitze."),
            ("matrix", buildingBlocks, "Tabelle als 2×2-Raster aus Kästen; die Kopfzellen benennen die beiden Achsen."),
            ("comparison", buildingBlocks, "Tabelle mit gleich breiten Spalten, die Optionen nach denselben Kriterien nebeneinanderstellt."),
            ("chart-bar", buildingBlocks, "Balkendiagramm aus einer Tabelle mit <caption>, Kopfzellen und einer Zahl je Zelle. Die Tabelle bleibt für Screenreader, das SVG zeichnet die App."),
            ("chart-bar-horizontal", buildingBlocks, "Waagerechtes Balkendiagramm aus einer Tabelle mit <caption>, Kopfzellen und einer Zahl je Zelle. Die Tabelle bleibt für Screenreader."),
            ("chart-bar-stacked", buildingBlocks, "Gestapeltes Balkendiagramm aus einer Tabelle mit <caption>, Kopfzellen und einer Zahl je Zelle; alle Werte ab null. Die Tabelle bleibt für Screenreader."),
            ("chart-donut", buildingBlocks, "Donutdiagramm aus einer Tabelle mit <caption>, Kopfzellen und einer Spalte; höchstens sechs Teile über null. Die Tabelle bleibt für Screenreader."),
            ("muted", text, "Nebentext für Quellen und Anmerkungen, in gedämpfter Farbe mit geprüftem Kontrast."),
            ("visually-hidden", text, "Nur für Screenreader, nicht sichtbar – z. B. ein unsichtbarer Folientitel; bleibt in Folienliste und Textfassung."),
        ]
        let entrySize = SizeStep.allCases.map { ($0.className, sizes, "") }
        entries += entrySize
        return entries.map { name, group, description in
            let text = description.isEmpty
                ? L("Schrift in Stufe \(SizeStep.allCases.first { $0.className == name }?.display ?? "") der Typo-Skala; ändert nur das Aussehen, nie die Struktur.")
                : Localization.display(description)
            return ClassesEntry(name: name, group: Localization.display(group), description: text,
                                  tokenGroup: tokenGroups[group] ?? .boxes, example: example(for: name))
        }
    }

    /// Example HTML of a class; the texts follow the app language.
    static func example(`for` name: String) -> String {
        func w(_ text: String) -> String { Localization.display(text) }
        func columns(_ className: String) -> String {
            "<div class=\"\(className)\">\n  <div>\n    <p>\(w("Linke Spalte"))</p>\n  </div>\n  <div>\n    <p>\(w("Rechte Spalte"))</p>\n  </div>\n</div>"
        }
        func steps(_ className: String) -> String {
            "<ol class=\"\(className)\">\n  <li>\(w("Erster Schritt"))</li>\n  <li>\(w("Zweiter Schritt"))</li>\n  <li>\(w("Dritter Schritt"))</li>\n</ol>"
        }
        func hint(_ variant: CalloutVariant) -> String {
            "<div class=\"callout-\(variant.rawValue)\">\n  <p>\(w("Text des Hinweises"))</p>\n</div>"
        }
        if let step = SizeStep.allCases.first(where: { $0.className == name }) {
            return "<p class=\"\(name)\">\(L("Größe \(step.display)"))</p>"
        }
        switch name {
        case "columns", "columns-2-1", "columns-1-2":
            return columns(name)
        case "push-bottom", "push-right", "push-left", "push-center", "push-middle":
            return "<p class=\"\(name) muted\">\(w("Quelle: Beispielstudie"))</p>"
        case "box":
            return "<div class=\"box\">\n  <p>\(w("Inhalt des Kastens"))</p>\n</div>"
        case "callout-info": return hint(.info)
        case "callout-success": return hint(.success)
        case "callout-warning": return hint(.warning)
        case "callout-error": return hint(.error)
        case "flow-horizontal":
            return "<ol class=\"flow-horizontal\">\n  <li>\(w("Erster Schritt"))</li>\n  <li><mark>\(w("Zweiter Schritt"))</mark></li>\n  <li>\(w("Dritter Schritt"))</li>\n</ol>"
        case "flow-vertical": return steps("flow-vertical")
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
            let twoColumns = name == "chart-bar-stacked"
            return "<table class=\"\(name)\">\n  <caption>\(w("Umsatz je Quartal"))</caption>\n  <tr>\n    <td></td>\n    <th scope=\"col\">\(w("Web"))</th>\n"
                + (twoColumns ? "    <th scope=\"col\">\(w("App"))</th>\n" : "") + "  </tr>\n"
                + ["Q1": (30, 12), "Q2": (50, 20), "Q3": (38, 31)].sorted { $0.key < $1.key }.map { line, value in
                    "  <tr>\n    <th scope=\"row\">\(line)</th>\n    <td>\(value.0)</td>\n" + (twoColumns ? "    <td>\(value.1)</td>\n" : "") + "  </tr>\n"
                }.joined() + "</table>"
        case "muted":
            return "<p class=\"muted\">\(w("Nebentext, z. B. eine Quelle"))</p>"
        case "visually-hidden":
            return "<h2 class=\"visually-hidden\">\(w("Unsichtbarer Titel"))</h2>\n<p>\(w("Nur der Inhalt ist zu sehen."))</p>"
        default:
            return "<p class=\"\(name)\">\(name)</p>"
        }
    }

    /// Slide for the preview of an example: with the class name as title if the example has none.
    public static func exampleSlide(_ entry: ClassesEntry) -> Slide {
        let html = entry.example.contains("<h2") ? entry.example : "<h2>\(entry.name)</h2>\n" + entry.example
        return Slide(id: "example-\(entry.name)", html: html)
    }

    /// Suggestions at the cursor position: only in the value of a `class` attribute of a tag. `bereich` is the word typed so
    /// far (replaced on accepting); classes already in the attribute are omitted.
    /// - Parameter automatisch: while typing – then only once the current word has at least one character
    ///   (`class="a "` shows nothing, `class="a b"` does). By hand (⌥Esc) also without.
    public static func suggestions(in text: String, cursor: Int, automatically: Bool = false) -> (range: NSRange, entries: [ClassesEntry])? {
        let s = text as NSString
        guard cursor <= s.length else { return nil }
        // Look only at a window before the cursor: a tag is never that long, and every keystroke stays cheap.
        let window = max(0, cursor - 4000)
        let before = s.substring(with: NSRange(location: window, length: cursor - window)) as NSString
        let on = before.range(of: "<", options: .backwards).location
        guard on != NSNotFound, before.range(of: ">", options: .backwards).location == NSNotFound
                || before.range(of: ">", options: .backwards).location < on else { return nil }
        let tag = before.substring(from: on)
        guard let hits = tag.firstMatch(of: /\sclass\s*=\s*(["'])([^"'<>]*)$/) else { return nil }
        let quote = hits.1.first!
        let valueBefore = String(hits.2)
        let prefix = String(valueBefore.split(separator: " ", omittingEmptySubsequences: false).last ?? "")
        if automatically && prefix.isEmpty { return nil }
        // Rest of the attribute up to the closing quote.
        let after = s.substring(from: cursor)
        let valueAfter = String(after.prefix { $0 != quote && $0 != ">" })
        let present = Set((valueBefore.dropLast(prefix.count) + " " + valueAfter).split(separator: " ").map(String.init))
        let range = NSRange(location: cursor - (prefix as NSString).length, length: (prefix as NSString).length)
        let lowercase = prefix.lowercased()
        let entries = catalog.filter { $0.name.hasPrefix(lowercase) && !present.contains($0.name) }
        return (range, entries)
    }

    // MARK: Abstract preview

    /// Schema of a class for the class reference: surfaces of a slide whose position and kind show what the class does
    /// (ADR 0051). `nil` for names that are not in the catalog.
    public static func schema(`for` name: String) -> ClassesSchema? {
        typealias F = ClassesSchema.Area
        func f(_ x: Double, _ y: Double, _ b: Double, _ h: Double, _ kind: ClassesSchema.Kind, _ form: ClassesSchema.Form = .rectangle) -> F {
            F(x: x, y: y, width: b, height: h, kind: kind, form: form)
        }
        // Title at the top of every slide the same, gray for orientation.
        let title = [f(0.08, 0.10, 0.40, 0.06, .content)]
        let text = title + [f(0.08, 0.24, 0.70, 0.05, .content)]
        func columns(_ links: Double, _ right: Double) -> [F] {
            title + [f(0.08, 0.26, links, 0.60, .emphasized), f(0.92 - right, 0.26, right, 0.60, .emphasized)]
        }
        func move(x: Double, withTarget: Bool = false) -> [F] {
            text + (withTarget ? [f(0.08, 0.62, 0.84, 0.28, .target)] : []) + [f(x, withTarget ? 0.72 : 0.62, 0.40, withTarget ? 0.08 : 0.10, .emphasized)]
        }
        func boxes(horizontal: Bool, arrows: Bool) -> [F] {
            var areas = title
            for i in 0..<3 {
                let o = Double(i)
                areas.append(horizontal ? f(0.08 + 0.30 * o, 0.38, 0.24, 0.26, .box) : f(0.25, 0.24 + 0.24 * o, 0.50, 0.16, .box))
                if arrows && i < 2 {
                    areas.append(horizontal ? f(0.33 + 0.30 * o, 0.51, 0.04, 0, .strich, .arrow) : f(0.50, 0.40 + 0.24 * o, 0, 0.07, .strich, .arrow))
                }
            }
            return areas
        }
        func hint(_ tone: ClassesSchema.Tone) -> [F] {
            title + [f(0.08, 0.28, 0.84, 0.40, .hint(tone)), f(0.08, 0.28, 0.025, 0.40, .stripe(tone)),
                     f(0.14, 0.36, 0.06, 0.107, .stripe(tone), .circle), f(0.25, 0.38, 0.50, 0.05, .content), f(0.25, 0.50, 0.40, 0.04, .content)]
        }
        func chart(horizontal: Bool, stacked: Bool) -> [F] {
            var areas = title
            if horizontal {
                areas.append(f(0.20, 0.24, 0, 0.58, .strich, .line))
                for (i, w) in [0.30, 0.50, 0.38, 0.58].enumerated() { areas.append(f(0.20, 0.28 + 0.14 * Double(i), w, 0.09, .emphasized)) }
            } else {
                areas.append(f(0.10, 0.80, 0.80, 0, .strich, .line))
                for (i, h) in [0.30, 0.46, 0.36, 0.56].enumerated() {
                    let x = 0.16 + 0.18 * Double(i)
                    if stacked {
                        areas += [f(x, 0.80 - h, 0.12, h * 0.55, .content), f(x, 0.80 - h * 0.45, 0.12, h * 0.45, .emphasized)]
                    } else {
                        areas.append(f(x, 0.80 - h, 0.12, h, .emphasized))
                    }
                }
            }
            return areas
        }
        func size(_ height: Double) -> [F] {
            [f(0.08, 0.10, 0.40, 0.04, .content), f(0.08, 0.26, min(0.84, 0.16 + height * 2.6), height, .emphasized),
             f(0.08, 0.26 + height + 0.06, 0.60, 0.04, .content)]
        }
        let sizes: [String: Double] = ["size-sm": 0.04, "size-md": 0.055, "size-lg": 0.075, "size-xl": 0.10,
                                          "size-2xl": 0.13, "size-3xl": 0.17, "size-4xl": 0.22]
        let areas: [F]
        switch name {
        case "columns": areas = columns(0.40, 0.40)
        case "columns-2-1": areas = columns(0.56, 0.24)
        case "columns-1-2": areas = columns(0.24, 0.56)
        case "push-bottom": areas = move(x: 0.08, withTarget: true)
        case "push-left": areas = move(x: 0.08)
        case "push-center": areas = move(x: 0.30)
        case "push-middle": areas = title + [f(0.08, 0.50, 0.84, 0.20, .emphasized)]
        case "push-right": areas = move(x: 0.52)
        case "box":
            areas = title + [f(0.08, 0.28, 0.84, 0.52, .box), f(0.12, 0.36, 0.50, 0.05, .content),
                                f(0.12, 0.46, 0.70, 0.04, .content), f(0.12, 0.55, 0.60, 0.04, .content)]
        case "callout-info": areas = hint(.info)
        case "callout-success": areas = hint(.success)
        case "callout-warning": areas = hint(.warning)
        case "callout-error": areas = hint(.error)
        case "flow-horizontal": areas = boxes(horizontal: true, arrows: true)
        case "flow-vertical": areas = boxes(horizontal: false, arrows: true)
        case "group-horizontal": areas = boxes(horizontal: true, arrows: false)
        case "group-vertical": areas = boxes(horizontal: false, arrows: false)
        case "hierarchy":
            areas = title + [f(0.36, 0.24, 0.28, 0.14, .box), f(0.12, 0.58, 0.28, 0.14, .box), f(0.60, 0.58, 0.28, 0.14, .box),
                                f(0.50, 0.38, 0, 0.10, .strich, .line), f(0.26, 0.48, 0.48, 0, .strich, .line),
                                f(0.26, 0.48, 0, 0.10, .strich, .line), f(0.74, 0.48, 0, 0.10, .strich, .line)]
        case "cycle":
            areas = title + [f(0.08, 0.26, 0.24, 0.22, .box), f(0.38, 0.26, 0.24, 0.22, .box), f(0.68, 0.26, 0.24, 0.22, .box),
                                f(0.33, 0.37, 0.04, 0, .strich, .arrow), f(0.63, 0.37, 0.04, 0, .strich, .arrow),
                                f(0.80, 0.48, 0, 0.14, .strich, .line), f(0.80, 0.62, -0.60, 0, .strich, .line), f(0.20, 0.62, 0, -0.14, .strich, .arrow)]
        case "pyramid":
            areas = title + [f(0.38, 0.26, 0.24, 0.18, .box), f(0.26, 0.48, 0.48, 0.18, .box), f(0.14, 0.70, 0.72, 0.18, .box)]
        case "matrix":
            areas = title + [f(0.40, 0.26, 0.24, 0.10, .emphasized), f(0.68, 0.26, 0.24, 0.10, .emphasized),
                                f(0.08, 0.40, 0.28, 0.18, .emphasized), f(0.08, 0.62, 0.28, 0.18, .emphasized),
                                f(0.40, 0.40, 0.24, 0.18, .box), f(0.68, 0.40, 0.24, 0.18, .box),
                                f(0.40, 0.62, 0.24, 0.18, .box), f(0.68, 0.62, 0.24, 0.18, .box)]
        case "comparison":
            var table = title + [f(0.36, 0.26, 0.26, 0.10, .emphasized), f(0.66, 0.26, 0.26, 0.10, .emphasized)]
            for line in 0..<3 {
                let y = 0.40 + 0.16 * Double(line)
                table += [f(0.08, y, 0.24, 0.12, .emphasized), f(0.36, y, 0.26, 0.12, .box), f(0.66, y, 0.26, 0.12, .box)]
            }
            areas = table
        case "chart-bar": areas = chart(horizontal: false, stacked: false)
        case "chart-bar-horizontal": areas = chart(horizontal: true, stacked: false)
        case "chart-bar-stacked": areas = chart(horizontal: false, stacked: true)
        case "chart-donut":
            areas = title + [f(0.30, 0.24, 0.20, 0.356, .emphasized, .ring(of: 0, to: 0.5)), f(0.30, 0.24, 0.20, 0.356, .content, .ring(of: 0.5, to: 0.8)),
                                f(0.30, 0.24, 0.20, 0.356, .muted, .ring(of: 0.8, to: 1)),
                                f(0.58, 0.32, 0.20, 0.04, .emphasized), f(0.58, 0.44, 0.16, 0.04, .content), f(0.58, 0.56, 0.12, 0.04, .muted)]
        case "muted":
            areas = title + [f(0.08, 0.30, 0.70, 0.05, .content), f(0.08, 0.42, 0.70, 0.05, .muted), f(0.07, 0.405, 0.72, 0.08, .target),
                                f(0.08, 0.54, 0.60, 0.05, .content)]
        case "visually-hidden":
            areas = title + [f(0.08, 0.30, 0.70, 0.05, .content), f(0.08, 0.42, 0.50, 0.08, .invisible), f(0.08, 0.58, 0.60, 0.05, .content)]
        default:
            guard let height = sizes[name] else { return nil }
            areas = size(height)
        }
        return ClassesSchema(areas: areas)
    }
}

/// Abstract preview of a class: surfaces in fractions of the slide (0 to 1).
public struct ClassesSchema: Equatable, Sendable {
    public enum Tone: Equatable, Sendable { case info, success, warning, error }

    public enum Kind: Equatable, Sendable {
        /// Title, text: for orientation, gray.
        case content
        /// Paler than text: secondary text, chart parts.
        case muted
        /// The element that the class moves or divides: in accent color.
        case emphasized
        /// Box with border.
        case box
        /// The area where something lands, or a highlight: dashed border.
        case target
        /// Tinted surface and stripe of a note in the color of its variant.
        case hint(Tone)
        case stripe(Tone)
        /// Lines and arrows.
        case strich
        /// There for screen readers, not visible: dashed with a struck-through eye.
        case invisible

        /// What the class does, as opposed to mere orientation (title, text, axes).
        public var highlighted: Bool {
            switch self {
            case .content, .strich: false
            default: true
            }
        }
    }

    public enum Form: Equatable, Sendable {
        case rectangle, circle
        /// Ring segment of a donut from … to … (revolutions, 0 = top).
        case ring(of: Double, to: Double)
        /// Line or arrow from (x, y) by (breite, hoehe) – one of them may be zero or negative.
        case line, arrow
    }

    public struct Area: Equatable, Sendable {
        public let x: Double, y: Double, width: Double, height: Double
        public let kind: Kind
        public let form: Form

        init(x: Double, y: Double, width: Double, height: Double, kind: Kind, form: Form = .rectangle) {
            self.x = x; self.y = y; self.width = width; self.height = height; self.kind = kind; self.form = form
        }
    }

    public let areas: [Area]
}
