/// Eine einzelne Folie eines Decks, gespeichert als HTML-Fragment.
public struct Slide: Identifiable, Equatable, Sendable {
    public let id: String
    public var html: String
    /// Speaker Notes: nur für den Vortragenden, kein Folieninhalt (eigene Datei im Package).
    public var notizen: String
    /// Eigener Hintergrund der Folie (eigene Datei im Package); `nil` heißt „wie im Theme“ (ADR 0012).
    public var hintergrund: Hintergrund?
    /// Standard, Titelfolie, Section oder Statement – das Gerüst hüllt den Inhalt ein (ADR 0016).
    public var folienart: Folienart
    /// Bild abschwächen (ADR 0029); `nil` heißt „wie im Theme“.
    public var bildAbschwaechen: Bool?
    /// Textfarbe auf unverändertem Bild (ADR 0029); `nil` heißt „wie im Theme“.
    public var bildTextfarbe: BildTextfarbe?
    /// Überschreibt Gestaltungsoptionen des Themes für diese Folie (ADR 0054): Schlüssel der Option → Wert. Nicht Gesetztes gilt
    /// „wie im Theme“. Gültig sind nur Optionen der Folienart der Folie; `wirksamesFormat` filtert den Rest heraus.
    public var gestaltung: [String: String]

    public init(id: String, html: String, notizen: String = "", hintergrund: Hintergrund? = nil, folienart: Folienart = .standard,
                bildAbschwaechen: Bool? = nil, bildTextfarbe: BildTextfarbe? = nil, gestaltung: [String: String] = [:]) {
        self.id = id
        self.html = html
        self.notizen = notizen
        self.hintergrund = hintergrund
        self.folienart = folienart
        self.bildAbschwaechen = bildAbschwaechen
        self.bildTextfarbe = bildTextfarbe
        self.gestaltung = gestaltung
    }

    /// Die gültigen Überschreibungen: nur Optionen der Folienart, mit einem Wert aus ihrer Auswahl (ADR 0054).
    public var wirksamesFormat: [String: String] {
        let erlaubt = Dictionary(uniqueKeysWithValues: GestaltungsSchema.ueberschreibbar(fuer: wirksameFolienart).map { ($0.name, $0) })
        return gestaltung.filter { name, wert in erlaubt[name].map { GestaltungsSchema.gueltig(wert, fuer: $0) } ?? false }
    }

    /// Titel im Kasten (ADR 0029): Der Inhalt der Folie ist ein einziges Element mit der Klasse `box`.
    public var titelImKasten: Bool {
        let elemente = HTMLFragment(html).wurzel.kinderKnoten.compactMap { k -> HTMLElement? in
            if case .element(let e) = k { return e } else { return nil }
        }
        guard elemente.count == 1 else { return false }
        return (elemente[0].attribut("class") ?? "").split(separator: " ").contains("box")
    }

    /// Setzt oder entfernt den Kasten: eine einzelne `<hgroup>` bekommt die Klasse `box`, sonst kommt der ganze
    /// Inhalt in ein `<div class="box">`; beim Entfernen umgekehrt.
    public func mitTitelImKasten(_ an: Bool) -> Slide {
        var neu = self
        guard an != titelImKasten else { return neu }
        let getrimmt = html.trimmingCharacters(in: .whitespacesAndNewlines)
        if an {
            let einzigeHgroup = getrimmt.hasPrefix("<hgroup") && getrimmt.hasSuffix("</hgroup>")
                && getrimmt.components(separatedBy: "<hgroup").count == 2
            if einzigeHgroup, let ende = getrimmt.firstIndex(of: ">") {
                let tag = String(getrimmt[..<ende])
                let mitKlasse = tag.contains("class=\"")
                    ? tag.replacingOccurrences(of: "class=\"", with: "class=\"box ")
                    : tag + " class=\"box\""
                neu.html = mitKlasse + String(getrimmt[ende...])
            } else {
                neu.html = "<div class=\"box\">\n\(getrimmt)\n</div>"
            }
        } else if let treffer = getrimmt.wholeMatch(of: /<div class="box">\n?(.*)\n?<\/div>/.dotMatchesNewlines()) {
            neu.html = String(treffer.1).trimmingCharacters(in: .newlines)
        } else if let ende = getrimmt.firstIndex(of: ">") {
            let tag = String(getrimmt[..<ende])
                .replacingOccurrences(of: #" class="box""#, with: "")
                .replacingOccurrences(of: "class=\"box ", with: "class=\"")
                .replacingOccurrences(of: " box\"", with: "\"")
            neu.html = tag + String(getrimmt[ende...])
        }
        return neu
    }

    /// Text des Folientitels (`<h2>`, ADR 0035); `nil`, wenn es nicht genau einen nicht-leeren gibt.
    public var folientitel: String? {
        let titel = HTMLFragment(html).elemente("h2")
            .map(\.normalisierterText)
            .filter { !$0.isEmpty }
        return titel.count == 1 ? titel[0] : nil
    }

    /// Anzahl der `<h2>`-Elemente, leere eingeschlossen.
    var anzahlHauptueberschriften: Int {
        HTMLFragment(html).elemente("h2").count
    }

    /// Ob die Folie eine `<h1>` hat; die gehört der Seite im Export.
    var hatSeitenueberschrift: Bool {
        !HTMLFragment(html).elemente("h1").isEmpty
    }
}
