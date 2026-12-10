import Foundation

/// Diagramme: Balken und Donut (ADR 0042, Liniendiagramm vorerst zurückgenommen: ADR 0044). Die Quelle ist eine gewöhnliche Tabelle mit `<caption>` und
/// Kopfzellen; beim Anzeigen und im Export zeichnet das Gerüst daraus ein SVG in den Farben des Themes und blendet die
/// Tabelle nur visuell aus – für Screenreader bleibt sie die Textalternative, das SVG ist für sie ausgeblendet.
/// Die Slide selbst enthält weder SVG noch Farben.
public enum Diagramme {
    /// Geschätzte Breite eines Textes in Zeichnungseinheiten (Schrift 32 px).
    static func textBreite(_ text: String, fett: Bool) -> Double { Zeichner.textBreite(text, fett: fett) }

    /// Klasse der Tabelle = Art des Diagramms (eine Klasse je Variante, ADR 0024).
    enum Art: String, CaseIterable {
        case balken = "chart-bar", balkenWaagerecht = "chart-bar-horizontal", balkenGestapelt = "chart-bar-stacked"
        case donut = "chart-donut"
    }

    struct Reihe: Equatable {
        let name: String
        let werte: [Double]
    }

    /// Wo die Beschriftung steht: links (Standard), mittig oder rechts (Klasse push-center bzw. push-right an der `<caption>`).
    enum TitelLage: Equatable { case links, mitte, rechts }

    struct Gesamt: Equatable {
        let beschriftung: String
        let wert: String
    }

    struct Daten: Equatable {
        let titel: String
        /// Steht die `<caption>` nach den Zeilen oder hat sie `push-bottom`, erscheint die Beschriftung unter dem Diagramm.
        var titelUnten = false
        var titelLage = TitelLage.links
        let kategorien: [String]
        let reihen: [Reihe]
        /// Gesamtwert des Donuts aus der `<tfoot>`-Zeile: Beschriftung (Zeilenkopf) und Wert als Text, frei gewählt. `nil` ohne Fußzeile.
        var gesamt: Gesamt? = nil
        var alleWerte: [Double] { reihen.flatMap(\.werte) }
    }

    struct Skala: Equatable {
        let marken: [Double]
        var minimum: Double { marken.first ?? 0 }
        var maximum: Double { marken.last ?? 1 }
    }

    // MARK: Zahlen und Skala

    /// Liest eine Zahl in der Schreibweise der Sprache des Decks („1.234,5“ oder „1,234.5“); `%` und Währungen fallen weg.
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

    /// Runde Achsenmarken mit etwa fünf Schritten; schließt die Null ein.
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

    // MARK: Daten

    static func art(von tabelle: HTMLElement) -> Art? {
        let klassen = (tabelle.attribut("class") ?? "").split(separator: " ").map(String.init)
        return Art.allCases.first { klassen.contains($0.rawValue) }
    }

    /// Erste Zeile: Eckzelle und Namen der Reihen; jede weitere Zeile: Name der Kategorie und je Reihe eine Zahl.
    /// `nil`, wenn die Tabelle sich nicht als Diagramm lesen lässt.
    static func daten(aus tabelle: HTMLElement, sprache: String) -> Daten? {
        func zellen(_ zeile: HTMLElement) -> [HTMLElement] {
            zeile.kinderKnoten.compactMap { knoten in
                if case .element(let e) = knoten, e.name == "th" || e.name == "td" { return e }
                return nil
            }
        }
        // Die Fußzeile (`<tfoot>`) ist keine Kategorie: Sie trägt den Gesamtwert des Donuts.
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

    // MARK: Aufbereiten

    /// Ersetzt jede Diagramm-Tabelle durch `<div class="chart">` mit dem SVG und der visuell versteckten Tabelle.
    /// Tabellen, die sich nicht zeichnen lassen, bleiben unverändert sichtbar.
    static func bereite(_ html: String, sprache: String = "de", radius: Double = 12, luecke: Double = 8) -> String {
        guard html.contains("chart-") else { return html }
        return html.replacing(/<table\b([^>]*)>.*?<\/table>/.dotMatchesNewlines()) { treffer in
            let gesamt = String(treffer.0)
            guard let tabelle = HTMLFragment(gesamt).wurzel.kinder("table").first, let art = art(von: tabelle),
                  let daten = daten(aus: tabelle, sprache: sprache),
                  let svg = Zeichner(daten: daten, art: art, sprache: sprache, radius: radius, luecke: luecke).svg() else { return gesamt }
            // Weitere Klassen der Tabelle (push-bottom, push-right …) gehören dem sichtbaren Diagramm, nicht der versteckten Tabelle.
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

    // MARK: Probleme für die Regel

    /// Gründe, aus denen sich eine Diagramm-Tabelle nicht oder nur schlecht zeichnen lässt.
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

// MARK: - Zeichner

/// Erzeugt das SVG in den Pixeln der Folie (Breite der Folie abzüglich Rand), damit Schrift, Linien und Ecken direkt zu
/// den Tokens des Themes passen. Farben ausschließlich als Theme-Tokens, jeder Wert direkt beschriftet, nie nur Farbe.
private struct Zeichner {
    let daten: Diagramme.Daten
    let art: Diagramme.Art
    let sprache: String
    /// Radius der Kästen aus dem Theme (px); Balken runden ihre Enden damit.
    let radius: Double
    /// Abstand zwischen zwei Donut-Segmenten (px, Summe beider Seiten): Der Rahmen des Themes braucht Platz.
    var luecke: Double = 8

    private let breite = 1728.0, hoehe = 620.0
    private let donutAussen = 210.0

    /// Wie weit die Beschriftungen des Donuts links und rechts von der Mitte des Rings reichen (Lage nach Winkel, Breite geschätzt aus der
    /// Textlänge). So beginnt die Zeichnung links genau mit dem, was zu sehen ist, und der Donut sitzt bündig links.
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

    /// Breite der Zeichnung: Balken füllen die Folie, der Donut ist so breit wie Ring und Beschriftungen (mindestens so breit wie die
    /// Beschriftung des Diagramms), damit er links sitzt und sich mit push-center oder push-right verschieben lässt.
    private var svgBreite: Double {
        guard art == .donut else { return breite }
        let reichweite = donutReichweite
        return min(breite, max(reichweite.links + reichweite.rechts + 4, Self.textBreite(daten.titel, fett: true)).rounded())
    }

    /// Breite eines Textes in Zeichnungseinheiten (Schrift 32 px, SF Pro Text), geschätzt je Zeichen. Der Donut setzt seine Beschriftungen mit
    /// `textLength` genau auf diese Breite: Die linke Kante der Zeichnung stimmt dann mit Titel und Text überein, auch wenn die Schrift
    /// des Themes etwas breiter oder schmaler läuft.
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

    /// Mitte des Rings: Links steht nur so viel Platz, wie die Beschriftungen links brauchen.
    private var donutMitteX: Double { donutReichweite.links + 2 }

    /// Wo eine mittig gesetzte Beschriftung steht: bei Balken in der Mitte der Zeichnung, beim Donut über der Mitte des Rings
    /// (die Segmente links und rechts sind verschieden breit beschriftet, die Mitte der Zeichnung läge daneben). Eine Beschriftung,
    /// die breiter ist als der Platz links vom Ring, rutscht nach rechts, statt abgeschnitten zu werden.
    private var titelMitteX: Double {
        guard art == .donut else { return svgBreite / 2 }
        let halb = Self.textBreite(daten.titel, fett: true) / 2
        return min(max(donutMitteX, halb), svgBreite - halb)
    }

    /// Füllfarbe je Reihe und die Farbe für Text darauf.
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
        // Die Beschriftung steht links, mittig oder rechts (push-…-Klasse an der <caption>); steht die <caption> am Ende der
        // Tabelle, erscheint sie unter dem Diagramm in einem eigenen Streifen unterhalb der Zeichenfläche.
        let zusatz = daten.titelUnten && !daten.titel.isEmpty ? 60.0 : 0
        let titelY = daten.titelUnten ? hoehe + 40 : 40.0
        func y(_ wert: Double) -> String { wert == 40 ? "40" : zahl(wert) }
        let lage: String = switch daten.titelLage {
        case .links: "x=\"0\" y=\"\(y(titelY))\""
        case .mitte: "x=\"\(zahl(titelMitteX))\" y=\"\(y(titelY))\" text-anchor=\"middle\""
        case .rechts: "x=\"\(zahl(svgBreite))\" y=\"\(y(titelY))\" text-anchor=\"end\""
        }
        let titel = daten.titel.isEmpty ? "" : "<text class=\"titel\" \(lage)>\(maskiert(daten.titel))</text>\n"
        // Der Donut bekommt seine Breite als Stil: Das CSS dehnt SVGs auf die ganze Breite, und nur mit eigener Breite kann ihn push-center
        // verschieben.
        let stil = art == .donut ? " style=\"width: \(Int(svgBreite))px; max-width: 100%\"" : ""
        return "<svg viewBox=\"0 0 \(Int(svgBreite)) \(Int(hoehe + zusatz))\"\(stil) aria-hidden=\"true\" focusable=\"false\">\n\(titel)\(inhalt)</svg>"
    }

    private var oben: Double { daten.titel.isEmpty || daten.titelUnten ? 50 : 120 }
    private var mehrereReihen: Bool { daten.reihen.count > 1 }
    /// Balken mit mehreren Reihen brauchen eine Legende.
    private var legendeNoetig: Bool { mehrereReihen }

    // MARK: Hilfen

    private enum Seite { case oben, unten, rechts, links }

    /// Balken mit abgerundeten Enden an einer Seite; der Radius übersteigt nie die halbe Breite oder die Länge.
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

    // MARK: Senkrecht: Balken, gestapelt

    private func senkrecht() -> String? {
        let n = daten.kategorien.count
        guard n > 0 else { return nil }
        let stapel = art == .balkenGestapelt
        if stapel && daten.alleWerte.contains(where: { $0 < 0 }) { return nil }
        let summen = (0..<n).map { i in daten.reihen.reduce(0) { $0 + $1.werte[i] } }
        let hoechster = stapel ? (summen.max() ?? 0) : (daten.alleWerte.max() ?? 0)
        let skala = Diagramme.skala(minimum: stapel ? 0 : (daten.alleWerte.min() ?? 0), maximum: hoechster)
        // Platz links für die Zahlen der Achse: Sie beginnen bündig mit dem Titel, nicht mit einem festen Abstand.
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
        // Die Nulllinie liegt über den Balken, nicht darunter.
        s += nulllinie
        return s + legende()
    }

    // MARK: Waagerechte Balken

    private func waagerecht() -> String? {
        let n = daten.kategorien.count
        guard n > 0 else { return nil }
        let skala = Diagramme.skala(minimum: daten.alleWerte.min() ?? 0, maximum: daten.alleWerte.max() ?? 0)
        // Platz links für die Namen: Sie beginnen bündig mit dem Titel; lange Namen dürfen bis 420 breit werden.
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

    /// Ringsegment mit Lücke zum Nachbarn und abgerundeten Ecken (Radius des Themes, höchstens ein Drittel der Ringbreite).
    /// Der Rahmen kommt aus dem Stylesheet. `nil`, wenn das Segment zu schmal ist.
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
        // Mittelpunkte der Eckbögen: außen auf Radius aussen − r, innen auf innen + r, je r von der Kante entfernt.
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
        // Der Gesamtwert steht nur, wenn die Tabelle ihn in einer <tfoot>-Zeile nennt: Wert groß, Beschriftung klein darunter.
        if let gesamt = daten.gesamt {
            s += "<text class=\"summe\" x=\"\(zahl(mx))\" y=\"\(zahl(my + 8))\" text-anchor=\"middle\">\(maskiert(gesamt.wert))</text>\n"
            s += "<text class=\"achse\" x=\"\(zahl(mx))\" y=\"\(zahl(my + 52))\" text-anchor=\"middle\">\(maskiert(gesamt.beschriftung))</text>\n"
        }
        return s
    }
}

/// Regel „Diagramme“: Eine Diagramm-Tabelle muss sich zeichnen lassen und lesbar bleiben. Nur ein Hinweis (ADR 0042).
struct DiagrammeRegel: Regel {
    let id = RegelID.diagramme
    var standardStufe: Befund.Stufe { .zuPruefen }

    func pruefe(_ slide: Slide) -> [Befund] {
        HTMLFragment(slide.html).elemente("table")
            .flatMap { Diagramme.probleme(in: $0, sprache: "de") }
            .map { befund(slide, $0) }
    }
}
