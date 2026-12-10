import Foundation

/// Charts: bars and donut (ADR 0042, line chart withdrawn for now: ADR 0044). The source is an ordinary table with `<caption>` and
/// header cells; on display and in the export the scaffold draws an SVG from it in the colors of the Theme and hides the
/// table only visually – for screen readers it remains the text alternative, the SVG is hidden from them.
/// The slide itself contains neither SVG nor colors.
public enum Diagramme {
    /// Estimated width of a text in drawing units (font 32 px).
    static func textBreite(_ text: String, fett: Bool) -> Double { Zeichner.textBreite(text, fett: fett) }

    /// Class of the table = kind of chart (one class per variant, ADR 0024).
    enum Art: String, CaseIterable {
        case balken = "chart-bar", balkenWaagerecht = "chart-bar-horizontal", balkenGestapelt = "chart-bar-stacked"
        case donut = "chart-donut"
    }

    struct Reihe: Equatable {
        let name: String
        let werte: [Double]
    }

    /// Where the label sits: left (default), centered or right (class push-center or push-right on the `<caption>`).
    enum TitelLage: Equatable { case links, mitte, rechts }

    struct Gesamt: Equatable {
        let beschriftung: String
        let wert: String
    }

    struct Daten: Equatable {
        let titel: String
        /// If the `<caption>` comes after the rows or has `push-bottom`, the label appears below the chart.
        var titelUnten = false
        var titelLage = TitelLage.links
        let kategorien: [String]
        let reihen: [Reihe]
        /// Total value of the donut from the `<tfoot>` row: label (row header) and value as text, freely chosen. `nil` without a footer row.
        var gesamt: Gesamt? = nil
        var alleWerte: [Double] { reihen.flatMap(\.werte) }
    }

    struct Skala: Equatable {
        let marken: [Double]
        var minimum: Double { marken.first ?? 0 }
        var maximum: Double { marken.last ?? 1 }
    }

    // MARK: Numbers and scale

    /// Reads a number in the notation of the deck language („1.234,5“ or „1,234.5“); `%` and currencies are dropped.
    static func zahl(_ text: String, sprache: String) -> Double? {
        var t = text.filter { !$0.isWhitespace && $0 != "\u{00A0}" }
        for zeichen in ["%", "€", "$", "£"] { t = t.replacingOccurrences(of: zeichen, with: "") }
        t = t.replacingOccurrences(of: "−", with: "-")
        guard !t.isEmpty else { return nil }
        if sprache.lowercased().hasPrefix("de") {
            if t.firstMatch(of: /^-?\d{1,3}(\.\d{3})+(,\d+)?$/) != nil {
                t = t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                t = t.replacingOccurrences(of: ",", with: ".")
            }
        } else if t.firstMatch(of: /^-?\d{1,3}(,\d{3})+(\.\d+)?$/) != nil {
            t = t.replacingOccurrences(of: ",", with: "")
        } else {
            t = t.replacingOccurrences(of: ",", with: ".")
        }
        guard t.firstMatch(of: /^-?\d+(\.\d+)?$/) != nil else { return nil }
        return Double(t)
    }

    /// Round axis ticks with about five steps; includes zero.
    static func skala(minimum: Double, maximum: Double) -> Skala {
        let unten = min(minimum, 0), oben = max(maximum, 0)
        let spanne = oben - unten
        guard spanne > 0 else { return Skala(marken: [0, 1]) }
        let roh = spanne / 5
        let potenz = pow(10, floor(log10(roh)))
        let schritt = ([1, 2, 2.5, 5, 10].map { $0 * potenz }.first { $0 >= roh * 0.999_999 }) ?? 10 * potenz
        let start = floor(unten / schritt) * schritt
        let ende = ceil(oben / schritt) * schritt
        let anzahl = Int((((ende - start) / schritt)).rounded())
        return Skala(marken: (0...anzahl).map { ((start + Double($0) * schritt) * 1_000_000).rounded() / 1_000_000 })
    }

    // MARK: Data

    static func art(von tabelle: HTMLElement) -> Art? {
        let klassen = (tabelle.attribut("class") ?? "").split(separator: " ").map(String.init)
        return Art.allCases.first { klassen.contains($0.rawValue) }
    }

    /// First row: corner cell and names of the series; each further row: name of the category and one number per series.
    /// `nil` if the table cannot be read as a chart.
    static func daten(aus tabelle: HTMLElement, sprache: String) -> Daten? {
        func zellen(_ zeile: HTMLElement) -> [HTMLElement] {
            zeile.kinderKnoten.compactMap { knoten in
                if case .element(let e) = knoten, e.name == "th" || e.name == "td" { return e }
                return nil
            }
        }
        // The footer row (`<tfoot>`) is not a category: it carries the total value of the donut.
        let fusszeilen = tabelle.nachfahren("tfoot").flatMap { $0.nachfahren("tr") }
        let zeilen = tabelle.nachfahren("tr").filter { zeile in !fusszeilen.contains { $0 === zeile } }
        guard zeilen.count >= 2 else { return nil }
        let kopf = zellen(zeilen[0])
        guard kopf.count >= 2 else { return nil }
        let namen = kopf.dropFirst().map(\.normalisierterText)
        var kategorien: [String] = []
        var spalten = Array(repeating: [Double](), count: namen.count)
        for zeile in zeilen.dropFirst() {
            let z = zellen(zeile)
            guard z.count == kopf.count else { return nil }
            kategorien.append(z[0].normalisierterText)
            for (i, zelle) in z.dropFirst().enumerated() {
                guard let wert = zahl(zelle.normalisierterText, sprache: sprache) else { return nil }
                spalten[i].append(wert)
            }
        }
        let beschriftung = tabelle.kinder("caption").first
        let klassen = (beschriftung?.attribut("class") ?? "").split(separator: " ").map(String.init)
        let lage: TitelLage = klassen.contains("push-center") ? .mitte : klassen.contains("push-right") ? .rechts : .links
        let elemente = tabelle.kinderKnoten.compactMap { knoten -> HTMLElement? in
            if case .element(let e) = knoten { e } else { nil }
        }
        let ersteZeile = elemente.firstIndex { ["tr", "thead", "tbody", "tfoot"].contains($0.name) }
        let ort = beschriftung.flatMap { b in elemente.firstIndex { $0 === b } }
        let unten = klassen.contains("push-bottom") || (ort != nil && ersteZeile != nil && ort! > ersteZeile!)
        let summe = fusszeilen.first.map(zellen).flatMap { z in
            z.count >= 2 ? Gesamt(beschriftung: z[0].normalisierterText, wert: z[1].normalisierterText) : nil
        }
        return Daten(titel: beschriftung?.normalisierterText ?? "", titelUnten: unten, titelLage: lage, kategorien: kategorien,
                     reihen: zip(namen, spalten).map { Reihe(name: $0, werte: $1) }, gesamt: summe)
    }

    // MARK: Processing

    /// Replaces each chart table with `<div class="chart">` containing the SVG and the visually hidden table.
    /// Tables that cannot be drawn stay visible unchanged.
    static func bereite(_ html: String, sprache: String = "de", radius: Double = 12, luecke: Double = 8) -> String {
        guard html.contains("chart-") else { return html }
        return html.replacing(/<table\b([^>]*)>.*?<\/table>/.dotMatchesNewlines()) { treffer in
            let gesamt = String(treffer.0)
            guard let tabelle = HTMLFragment(gesamt).wurzel.kinder("table").first, let art = art(von: tabelle),
                  let daten = daten(aus: tabelle, sprache: sprache),
                  let svg = Zeichner(daten: daten, art: art, sprache: sprache, radius: radius, luecke: luecke).svg() else { return gesamt }
            // Other classes of the table (push-bottom, push-right …) belong to the visible chart, not to the hidden table.
            let artKlassen = Set(Art.allCases.map(\.rawValue))
            var weitere: [String] = []
            let versteckt = gesamt.replacing(/<table\b([^>]*?)class=(["'])([^"']*)\2/) { t in
                let klassen = t.3.split(whereSeparator: \.isWhitespace).map(String.init)
                weitere = klassen.filter { !artKlassen.contains($0) && $0 != "visually-hidden" }
                let eigene = klassen.filter { artKlassen.contains($0) }
                return "<table\(t.1)class=\"\(eigene.joined(separator: " ")) visually-hidden\""
            }
            return "<div class=\"\((["chart"] + weitere).joined(separator: " "))\">\n\(svg)\n\(versteckt)\n</div>"
        }
    }

    // MARK: Problems for the rule

    /// Reasons why a chart table cannot be drawn, or only poorly.
    static func probleme(in tabelle: HTMLElement, sprache: String) -> [String] {
        guard let art = art(von: tabelle) else { return [] }
        let anders = sprache.lowercased().hasPrefix("de") ? "en" : "de"
        guard let daten = daten(aus: tabelle, sprache: sprache) ?? daten(aus: tabelle, sprache: anders) else {
            return [L("Die Tabelle lässt sich nicht als Diagramm zeichnen: Jede Zelle außer den Köpfen braucht eine Zahl, und jede Zeile gleich viele Zellen.")]
        }
        let werte = daten.alleWerte
        switch art {
        case .donut:
            let erste = daten.reihen[0].werte
            if erste.contains(where: { $0 < 0 }) || erste.reduce(0, +) <= 0 {
                return [L("Ein Donutdiagramm braucht Werte über null; negative Werte lassen sich nicht als Anteile zeigen.")]
            }
            if erste.count > 6 {
                return [L("Ein Donutdiagramm mit mehr als sechs Teilen ist schwer zu lesen. Fasse kleine Teile zu „Sonstige“ zusammen.")]
            }
        case .balkenGestapelt:
            if werte.contains(where: { $0 < 0 }) {
                return [L("Gestapelte Balken lassen sich mit negativen Werten nicht zeichnen.")]
            }
        case .balken, .balkenWaagerecht:
            if werte.count > 24 {
                return [L("Das Diagramm hat sehr viele Werte; die Beschriftungen können sich überdecken. Zeige weniger Werte oder teile es auf.")]
            }
        }
        return []
    }
}

// MARK: - Renderer

/// Produces the SVG in the pixels of the slide (slide width minus margin) so that font, lines and corners fit the
/// Tokens of the Theme directly. Colors exclusively as Theme tokens, every value labeled directly, never color alone.
private struct Zeichner {
    let daten: Diagramme.Daten
    let art: Diagramme.Art
    let sprache: String
    /// Radius of the boxes from the Theme (px); bars round their ends with it.
    let radius: Double
    /// Gap between two donut segments (px, sum of both sides): the frame of the Theme needs room.
    var luecke: Double = 8

    private let breite = 1728.0, hoehe = 620.0
    private let donutAussen = 210.0

    /// How far the donut labels extend left and right of the center of the ring (position by angle, width estimated from the
    /// text length). This way the drawing starts on the left exactly with what is visible, and the donut sits flush left.
    private var donutReichweite: (links: Double, rechts: Double) {
        let werte = daten.reihen.first?.werte ?? []
        let summe = werte.reduce(0, +)
        var links = donutAussen, rechts = donutAussen, winkel = -Double.pi / 2
        guard summe > 0 else { return (links, rechts) }
        for (i, wert) in werte.enumerated() where wert > 0 {
            let ende = winkel + wert / summe * 2 * .pi
            let mitte = (winkel + ende) / 2
            let text = Self.textBreite("\(daten.kategorien[i]) \(Int((wert / summe * 100).rounded())) %", fett: false)
            let x = (donutAussen + 30) * cos(mitte)
            if x >= 0 { rechts = max(rechts, x + text) } else { links = max(links, -x + text) }
            winkel = ende
        }
        return (links, rechts)
    }

    /// Width of the drawing: bars fill the slide, the donut is as wide as ring and labels (at least as wide as the
    /// chart label) so that it sits on the left and can be shifted with push-center or push-right.
    private var svgBreite: Double {
        guard art == .donut else { return breite }
        let reichweite = donutReichweite
        return min(breite, max(reichweite.links + reichweite.rechts + 4, Self.textBreite(daten.titel, fett: true)).rounded())
    }

    /// Width of a text in drawing units (font 32 px, SF Pro Text), estimated per character. The donut sets its labels with
    /// `textLength` exactly to this width: the left edge of the drawing then matches title and text, even if the font
    /// of the Theme runs slightly wider or narrower.
    static func textBreite(_ text: String, fett: Bool) -> Double {
        let schmal = Set("iljtfrI.,;:'!|"), breit = Set("mwMW@%"), grossBuchstaben = CharacterSet.uppercaseLetters
        var em = 0.0
        for zeichen in text {
            if zeichen == " " { em += 0.26 }
            else if zeichen.isNumber { em += 0.6 }
            else if zeichen == "%" { em += 0.88 }
            else if schmal.contains(zeichen) { em += 0.3 }
            else if breit.contains(zeichen) { em += 0.86 }
            else if zeichen.unicodeScalars.allSatisfy({ grossBuchstaben.contains($0) }) { em += 0.66 }
            else { em += 0.55 }
        }
        return (em * 32 * (fett ? 1.04 : 1.02)).rounded(.up)
    }

    /// Center of the ring: on the left there is only as much room as the labels on the left need.
    private var donutMitteX: Double { donutReichweite.links + 2 }

    /// Where a centered label sits: for bars in the middle of the drawing, for the donut above the center of the ring
    /// (the segments left and right are labeled with different widths, the middle of the drawing would be off). A label
    /// wider than the space left of the ring moves to the right instead of being cut off.
    private var titelMitteX: Double {
        guard art == .donut else { return svgBreite / 2 }
        let halb = Self.textBreite(daten.titel, fett: true) / 2
        return min(max(donutMitteX, halb), svgBreite - halb)
    }

    /// Fill color per series and the color for text on it.
    private static let palette: [(fuellung: String, darauf: String)] = [
        ("var(--color-chart-1)", "var(--color-on-accent)"), ("var(--color-chart-2)", "var(--color-background)"),
        ("var(--color-chart-3)", "var(--color-background)"), ("var(--color-chart-4)", "var(--color-background)"),
        ("var(--color-chart-5)", "var(--color-background)"), ("var(--color-chart-6)", "var(--color-background)"),
    ]
    private func farbe(_ i: Int) -> (fuellung: String, darauf: String) { Self.palette[i % Self.palette.count] }

    private var deutsch: Bool { sprache.lowercased().hasPrefix("de") }
    private var formatierer: NumberFormatter {
        let f = NumberFormatter()
        f.locale = Locale(identifier: deutsch ? "de_DE" : "en_US")
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 0
        f.usesGroupingSeparator = true
        return f
    }
    private func text(_ wert: Double) -> String { formatierer.string(from: NSNumber(value: wert)) ?? "\(wert)" }
    private func zahl(_ wert: Double) -> String { String(format: "%.1f", wert) }
    private func maskiert(_ t: String) -> String { CodeBlock.maskiert(t) }

    func svg() -> String? {
        let inhalt: String
        switch art {
        case .balken, .balkenGestapelt:
            guard let teil = senkrecht() else { return nil }
            inhalt = teil
        case .balkenWaagerecht:
            guard let teil = waagerecht() else { return nil }
            inhalt = teil
        case .donut:
            guard let teil = donut() else { return nil }
            inhalt = teil
        }
        // The label sits left, centered or right (push-… class on the <caption>); if the <caption> is at the end of the
        // table, it appears below the chart in a separate strip below the drawing area.
        let zusatz = daten.titelUnten && !daten.titel.isEmpty ? 60.0 : 0
        let titelY = daten.titelUnten ? hoehe + 40 : 40.0
        func y(_ wert: Double) -> String { wert == 40 ? "40" : zahl(wert) }
        let lage: String = switch daten.titelLage {
        case .links: "x=\"0\" y=\"\(y(titelY))\""
        case .mitte: "x=\"\(zahl(titelMitteX))\" y=\"\(y(titelY))\" text-anchor=\"middle\""
        case .rechts: "x=\"\(zahl(svgBreite))\" y=\"\(y(titelY))\" text-anchor=\"end\""
        }
        let titel = daten.titel.isEmpty ? "" : "<text class=\"titel\" \(lage)>\(maskiert(daten.titel))</text>\n"
        // The donut gets its width as a style: the CSS stretches SVGs to the full width, and only with its own width can push-center
        // shift it.
        let stil = art == .donut ? " style=\"width: \(Int(svgBreite))px; max-width: 100%\"" : ""
        return "<svg viewBox=\"0 0 \(Int(svgBreite)) \(Int(hoehe + zusatz))\"\(stil) aria-hidden=\"true\" focusable=\"false\">\n\(titel)\(inhalt)</svg>"
    }

    private var oben: Double { daten.titel.isEmpty || daten.titelUnten ? 50 : 120 }
    private var mehrereReihen: Bool { daten.reihen.count > 1 }
    /// Bars with several series need a legend.
    private var legendeNoetig: Bool { mehrereReihen }

    // MARK: Helpers

    private enum Seite { case oben, unten, rechts, links }

    /// Bar with rounded ends on one side; the radius never exceeds half the width or the length.
    private func balken(x: Double, y: Double, b: Double, h: Double, seite: Seite?, farbe i: Int, klasse: String = "bar") -> String {
        let stil = "style=\"fill: \(farbe(i).fuellung)\""
        guard let seite, radius > 0 else {
            return "<rect class=\"\(klasse)\" x=\"\(zahl(x))\" y=\"\(zahl(y))\" width=\"\(zahl(b))\" height=\"\(zahl(h))\" \(stil)/>\n"
        }
        let quer = (seite == .oben || seite == .unten) ? b : h
        let laenge = (seite == .oben || seite == .unten) ? h : b
        let r = min(radius, quer / 2, laenge)
        let rr = zahl(r)
        let d: String
        switch seite {
        case .oben:
            d = "M \(zahl(x)) \(zahl(y + h)) V \(zahl(y + r)) A \(rr) \(rr) 0 0 1 \(zahl(x + r)) \(zahl(y)) H \(zahl(x + b - r)) A \(rr) \(rr) 0 0 1 \(zahl(x + b)) \(zahl(y + r)) V \(zahl(y + h)) Z"
        case .unten:
            d = "M \(zahl(x)) \(zahl(y)) V \(zahl(y + h - r)) A \(rr) \(rr) 0 0 0 \(zahl(x + r)) \(zahl(y + h)) H \(zahl(x + b - r)) A \(rr) \(rr) 0 0 0 \(zahl(x + b)) \(zahl(y + h - r)) V \(zahl(y)) Z"
        case .rechts:
            d = "M \(zahl(x)) \(zahl(y)) H \(zahl(x + b - r)) A \(rr) \(rr) 0 0 1 \(zahl(x + b)) \(zahl(y + r)) V \(zahl(y + h - r)) A \(rr) \(rr) 0 0 1 \(zahl(x + b - r)) \(zahl(y + h)) H \(zahl(x)) Z"
        case .links:
            d = "M \(zahl(x + b)) \(zahl(y)) H \(zahl(x + r)) A \(rr) \(rr) 0 0 0 \(zahl(x)) \(zahl(y + r)) V \(zahl(y + h - r)) A \(rr) \(rr) 0 0 0 \(zahl(x + r)) \(zahl(y + h)) H \(zahl(x + b)) Z"
        }
        return "<path class=\"\(klasse)\" d=\"\(d)\" \(stil)/>\n"
    }

    private func legende() -> String {
        guard legendeNoetig else { return "" }
        var x = 0.0
        var s = ""
        for (i, reihe) in daten.reihen.enumerated() {
            s += "<rect class=\"legende\" x=\"\(zahl(x))\" y=\"\(zahl(hoehe - 40))\" width=\"28\" height=\"28\" rx=\"\(zahl(min(radius, 14)))\" style=\"fill: \(farbe(i).fuellung)\"/>\n"
            s += "<text x=\"\(zahl(x + 42))\" y=\"\(zahl(hoehe - 16))\">\(maskiert(reihe.name))</text>\n"
            x += 90 + Double(reihe.name.count) * 18
        }
        return s
    }

    // MARK: Vertical: bars, stacked

    private func senkrecht() -> String? {
        let n = daten.kategorien.count
        guard n > 0 else { return nil }
        let stapel = art == .balkenGestapelt
        if stapel && daten.alleWerte.contains(where: { $0 < 0 }) { return nil }
        let summen = (0..<n).map { i in daten.reihen.reduce(0) { $0 + $1.werte[i] } }
        let hoechster = stapel ? (summen.max() ?? 0) : (daten.alleWerte.max() ?? 0)
        let skala = Diagramme.skala(minimum: stapel ? 0 : (daten.alleWerte.min() ?? 0), maximum: hoechster)
        // Room on the left for the axis numbers: they start flush with the title, not with a fixed offset.
        let zeichen = Double(skala.marken.map { text($0).count }.max() ?? 2)
        let links = max(70.0, zeichen * 16 + 24), rechts = 30.0
        let unten = legendeNoetig ? 130.0 : 76.0
        let plotBreite = breite - links - rechts, plotHoehe = hoehe - oben - unten
        func y(_ w: Double) -> Double { oben + plotHoehe - (w - skala.minimum) / (skala.maximum - skala.minimum) * plotHoehe }
        let band = plotBreite / Double(n)
        var s = ""
        for marke in skala.marken {
            if marke != 0 { s += "<line class=\"gitter\" x1=\"\(zahl(links))\" x2=\"\(zahl(links + plotBreite))\" y1=\"\(zahl(y(marke)))\" y2=\"\(zahl(y(marke)))\"/>\n" }
            s += "<text class=\"achse\" x=\"\(zahl(links - 20))\" y=\"\(zahl(y(marke) + 9))\" text-anchor=\"end\">\(text(marke))</text>\n"
        }
        let nulllinie = "<line class=\"nulllinie\" x1=\"\(zahl(links))\" x2=\"\(zahl(links + plotBreite))\" y1=\"\(zahl(y(0)))\" y2=\"\(zahl(y(0)))\"/>\n"
        for (i, name) in daten.kategorien.enumerated() {
            let mitte = links + band * (Double(i) + 0.5)
            s += "<text class=\"achse\" x=\"\(zahl(mitte))\" y=\"\(zahl(oben + plotHoehe + 46))\" text-anchor=\"middle\">\(maskiert(name))</text>\n"
        }
        switch art {
        case .balkenGestapelt:
            let breiteBalken = min(band * 0.5, 150)
            for i in 0..<n {
                var unterkante = 0.0
                let mitte = links + band * (Double(i) + 0.5)
                let sichtbar = daten.reihen.indices.filter { daten.reihen[$0].werte[i] > 0 }
                for (j, reihe) in daten.reihen.enumerated() where reihe.werte[i] > 0 {
                    let wert = reihe.werte[i]
                    let kopf = y(unterkante + wert), fuss = y(unterkante)
                    let zuoberst = j == sichtbar.last
                    s += balken(x: mitte - breiteBalken / 2, y: kopf, b: breiteBalken, h: fuss - kopf, seite: zuoberst ? .oben : nil, farbe: j)
                    if fuss - kopf >= 44 {
                        s += "<text class=\"wert\" x=\"\(zahl(mitte))\" y=\"\(zahl((kopf + fuss) / 2 + 9))\" text-anchor=\"middle\" style=\"fill: \(farbe(j).darauf)\">\(text(wert))</text>\n"
                    }
                    unterkante += wert
                }
                s += "<text class=\"wert\" x=\"\(zahl(mitte))\" y=\"\(zahl(y(summen[i]) - 16))\" text-anchor=\"middle\">\(text(summen[i]))</text>\n"
            }
        default:
            let gruppe = min(band * 0.62, 180.0 * Double(daten.reihen.count))
            let einzeln = gruppe / Double(daten.reihen.count)
            for i in 0..<n {
                let start = links + band * (Double(i) + 0.5) - gruppe / 2
                for (j, reihe) in daten.reihen.enumerated() {
                    let wert = reihe.werte[i]
                    let x = start + Double(j) * einzeln
                    let kopf = min(y(wert), y(0)), hoeheBalken = abs(y(wert) - y(0))
                    s += balken(x: x + 4, y: kopf, b: max(einzeln - 8, 2), h: hoeheBalken, seite: wert >= 0 ? .oben : .unten, farbe: j)
                    let klein = einzeln < 70 ? " klein" : ""
                    let labelY = wert >= 0 ? kopf - 16 : kopf + hoeheBalken + 38
                    s += "<text class=\"wert\(klein)\" x=\"\(zahl(x + einzeln / 2))\" y=\"\(zahl(labelY))\" text-anchor=\"middle\">\(text(wert))</text>\n"
                }
            }
        }
        // The zero line lies above the bars, not below them.
        s += nulllinie
        return s + legende()
    }

    // MARK: Horizontal bars

    private func waagerecht() -> String? {
        let n = daten.kategorien.count
        guard n > 0 else { return nil }
        let skala = Diagramme.skala(minimum: daten.alleWerte.min() ?? 0, maximum: daten.alleWerte.max() ?? 0)
        // Room on the left for the names: they start flush with the title; long names may grow up to 420 wide.
        let namenBreite = Double(daten.kategorien.map(\.count).max() ?? 4) * 15 + 24
        let links = min(max(namenBreite, 90.0), 420.0), rechts = 130.0, unten = legendeNoetig ? 140.0 : 80.0
        let plotBreite = breite - links - rechts, plotHoehe = hoehe - oben - unten
        func x(_ w: Double) -> Double { links + (w - skala.minimum) / (skala.maximum - skala.minimum) * plotBreite }
        let band = plotHoehe / Double(n)
        var s = ""
        for marke in skala.marken {
            if marke != 0 { s += "<line class=\"gitter\" x1=\"\(zahl(x(marke)))\" x2=\"\(zahl(x(marke)))\" y1=\"\(zahl(oben))\" y2=\"\(zahl(oben + plotHoehe))\"/>\n" }
            s += "<text class=\"achse\" x=\"\(zahl(x(marke)))\" y=\"\(zahl(oben + plotHoehe + 44))\" text-anchor=\"middle\">\(text(marke))</text>\n"
        }
        let gruppe = min(band * 0.64, 70.0 * Double(daten.reihen.count)), einzeln = gruppe / Double(daten.reihen.count)
        for (i, name) in daten.kategorien.enumerated() {
            let start = oben + band * (Double(i) + 0.5) - gruppe / 2
            s += "<text class=\"achse\" x=\"\(zahl(links - 20))\" y=\"\(zahl(oben + band * (Double(i) + 0.5) + 9))\" text-anchor=\"end\">\(maskiert(name))</text>\n"
            for (j, reihe) in daten.reihen.enumerated() {
                let wert = reihe.werte[i]
                let y = start + Double(j) * einzeln
                let links0 = min(x(wert), x(0)), laenge = abs(x(wert) - x(0))
                s += balken(x: links0, y: y + 3, b: laenge, h: max(einzeln - 6, 2), seite: wert >= 0 ? .rechts : .links, farbe: j)
                let positiv = wert >= 0
                s += "<text class=\"wert\" x=\"\(zahl(positiv ? links0 + laenge + 16 : links0 - 16))\" y=\"\(zahl(y + einzeln / 2 + 9))\" text-anchor=\"\(positiv ? "start" : "end")\">\(text(wert))</text>\n"
            }
        }
        s += "<line class=\"nulllinie\" x1=\"\(zahl(x(0)))\" x2=\"\(zahl(x(0)))\" y1=\"\(zahl(oben))\" y2=\"\(zahl(oben + plotHoehe))\"/>\n"
        return s + legende()
    }

    // MARK: Donut

    /// Ring segment with a gap to its neighbor and rounded corners (radius of the Theme, at most a third of the ring width).
    /// The frame comes from the stylesheet. `nil` if the segment is too narrow.
    private func segment(von start: Double, bis ende: Double, aussen: Double, innen: Double, mx: Double, my: Double) -> String? {
        let r = min(radius, (aussen - innen) / 3)
        let luecke = self.luecke / 2
        func p(_ rad: Double, _ w: Double) -> String { "\(zahl(mx + rad * cos(w))) \(zahl(my + rad * sin(w)))" }
        let d0 = luecke / innen, d1 = luecke / aussen
        guard ende - start - 2 * d0 > 0.02 else { return nil }
        let gross0 = (ende - start - 2 * d0) > .pi ? 1 : 0
        if r <= 0 {
            let a0i = start + d0, a1i = ende - d0, a0a = start + d1, a1a = ende - d1
            return "M \(p(aussen, a0a)) A \(zahl(aussen)) \(zahl(aussen)) 0 \(gross0) 1 \(p(aussen, a1a)) L \(p(innen, a1i)) A \(zahl(innen)) \(zahl(innen)) 0 \(gross0) 0 \(p(innen, a0i)) Z"
        }
        // Centers of the corner arcs: outside at radius aussen − r, inside at innen + r, each r away from the edge.
        let ca = aussen - r, ci = innen + r
        let ta = asin(r / ca), ti = asin(r / ci)
        let a0 = start + d0, a1 = ende - d0
        let w0a = a0 + ta, w1a = a1 - ta, w0i = a0 + ti, w1i = a1 - ti
        guard w1a > w0a, w1i > w0i else { return nil }
        let rr = zahl(r)
        let grossA = (w1a - w0a) > .pi ? 1 : 0, grossI = (w1i - w0i) > .pi ? 1 : 0
        return "M \(p(aussen, w0a)) A \(zahl(aussen)) \(zahl(aussen)) 0 \(grossA) 1 \(p(aussen, w1a))"
            + " A \(rr) \(rr) 0 0 1 \(p(ca * cos(ta), a1))"
            + " L \(p(ci * cos(ti), a1))"
            + " A \(rr) \(rr) 0 0 1 \(p(innen, w1i))"
            + " A \(zahl(innen)) \(zahl(innen)) 0 \(grossI) 0 \(p(innen, w0i))"
            + " A \(rr) \(rr) 0 0 1 \(p(ci * cos(ti), a0))"
            + " L \(p(ca * cos(ta), a0))"
            + " A \(rr) \(rr) 0 0 1 \(p(aussen, w0a)) Z"
    }

    private func donut() -> String? {
        guard let reihe = daten.reihen.first else { return nil }
        let werte = reihe.werte
        let summe = werte.reduce(0, +)
        guard summe > 0, !werte.contains(where: { $0 < 0 }) else { return nil }
        let mx = donutMitteX, my = (hoehe + oben) / 2
        let aussen = min(donutAussen, (hoehe - oben - 40) / 2), innen = aussen * 0.72
        let groesster = werte.firstIndex(of: werte.max() ?? 0)
        var s = ""
        var winkel = -Double.pi / 2
        for (i, wert) in werte.enumerated() where wert > 0 {
            let anteil = wert / summe
            let ende = winkel + anteil * 2 * .pi
            let mitte = (winkel + ende) / 2
            func punkt(_ r: Double, _ a: Double) -> String { "\(zahl(mx + r * cos(a))) \(zahl(my + r * sin(a)))" }
            let pfad: String
            if anteil > 0.9999 {
                pfad = "M \(zahl(mx + aussen)) \(zahl(my)) A \(zahl(aussen)) \(zahl(aussen)) 0 1 1 \(zahl(mx - aussen)) \(zahl(my)) A \(zahl(aussen)) \(zahl(aussen)) 0 1 1 \(zahl(mx + aussen)) \(zahl(my)) Z M \(zahl(mx + innen)) \(zahl(my)) A \(zahl(innen)) \(zahl(innen)) 0 1 0 \(zahl(mx - innen)) \(zahl(my)) A \(zahl(innen)) \(zahl(innen)) 0 1 0 \(zahl(mx + innen)) \(zahl(my)) Z"
            } else if let teil = segment(von: winkel, bis: ende, aussen: aussen, innen: innen, mx: mx, my: my) {
                pfad = teil
            } else {
                let gross = anteil > 0.5 ? 1 : 0
                pfad = "M \(punkt(aussen, winkel)) A \(zahl(aussen)) \(zahl(aussen)) 0 \(gross) 1 \(punkt(aussen, ende)) L \(punkt(innen, ende)) A \(zahl(innen)) \(zahl(innen)) 0 \(gross) 0 \(punkt(innen, winkel)) Z"
            }
            s += "<path class=\"segment\" d=\"\(pfad)\" fill-rule=\"evenodd\" style=\"fill: \(farbe(i).fuellung)\"/>\n"
            let prozent = Int((anteil * 100).rounded())
            let rechts = cos(mitte) >= 0
            let beschriftung = maskiert("\(daten.kategorien[i]) \(prozent) %")
            let stark = i == groesster ? " stark" : ""
            let breiteText = Self.textBreite("\(daten.kategorien[i]) \(prozent) %", fett: false)
            s += "<text class=\"wert\(stark)\" x=\"\(zahl(mx + (aussen + 30) * cos(mitte)))\" y=\"\(zahl(my + (aussen + 30) * sin(mitte) + 9))\" text-anchor=\"\(rechts ? "start" : "end")\" textLength=\"\(zahl(breiteText))\" lengthAdjust=\"spacing\">\(beschriftung)</text>\n"
            winkel = ende
        }
        // The total value only appears if the table names it in a <tfoot> row: value large, label small below it.
        if let gesamt = daten.gesamt {
            s += "<text class=\"summe\" x=\"\(zahl(mx))\" y=\"\(zahl(my + 8))\" text-anchor=\"middle\">\(maskiert(gesamt.wert))</text>\n"
            s += "<text class=\"achse\" x=\"\(zahl(mx))\" y=\"\(zahl(my + 52))\" text-anchor=\"middle\">\(maskiert(gesamt.beschriftung))</text>\n"
        }
        return s
    }
}

/// Rule „Diagramme“: a chart table must be drawable and stay readable. Only a hint (ADR 0042).
struct DiagrammeRegel: Regel {
    let id = RegelID.diagramme
    var standardStufe: Befund.Stufe { .zuPruefen }

    func pruefe(_ slide: Slide) -> [Befund] {
        HTMLFragment(slide.html).elemente("table")
            .flatMap { Diagramme.probleme(in: $0, sprache: "de") }
            .map { befund(slide, $0) }
    }
}
