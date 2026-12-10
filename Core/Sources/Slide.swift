/// A single slide of a deck, stored as an HTML fragment.
public struct Slide: Identifiable, Equatable, Sendable {
    public let id: String
    public var html: String
    /// Speaker notes: only for the presenter, not slide content (own file in the package).
    public var notizen: String
    /// The slide's own background (own file in the package); `nil` means „as in the Theme“ (ADR 0012).
    public var hintergrund: Hintergrund?
    /// Standard, Titelfolie, Section or Statement – the scaffold wraps the content (ADR 0016).
    public var folienart: Folienart
    /// Dim image (ADR 0029); `nil` means „as in the Theme“.
    public var bildAbschwaechen: Bool?
    /// Text color on an unmodified image (ADR 0029); `nil` means „as in the Theme“.
    public var bildTextfarbe: BildTextfarbe?
    /// Overrides Gestaltungsoptionen of the Theme for this slide (ADR 0054): key of the option → value. Anything not set counts as
    /// „as in the Theme“. Only options of the slide's Folienart are valid; `wirksamesFormat` filters out the rest.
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

    /// The valid overrides: only options of the Folienart, with a value from their choices (ADR 0054).
    public var wirksamesFormat: [String: String] {
        let erlaubt = Dictionary(uniqueKeysWithValues: GestaltungsSchema.ueberschreibbar(fuer: wirksameFolienart).map { ($0.name, $0) })
        return gestaltung.filter { name, wert in erlaubt[name].map { GestaltungsSchema.gueltig(wert, fuer: $0) } ?? false }
    }

    /// Title in the box (ADR 0029): the slide's content is a single element with the class `box`.
    public var titelImKasten: Bool {
        let elemente = HTMLFragment(html).wurzel.kinderKnoten.compactMap { k -> HTMLElement? in
            if case .element(let e) = k { return e } else { return nil }
        }
        guard elemente.count == 1 else { return false }
        return (elemente[0].attribut("class") ?? "").split(separator: " ").contains("box")
    }

    /// Sets or removes the box: a single `<hgroup>` gets the class `box`, otherwise all the
    /// content goes into a `<div class="box">`; removing does the reverse.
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

    /// Text of the Folientitel (`<h2>`, ADR 0035); `nil` if there is not exactly one non-empty one.
    public var folientitel: String? {
        let titel = HTMLFragment(html).elemente("h2")
            .map(\.normalisierterText)
            .filter { !$0.isEmpty }
        return titel.count == 1 ? titel[0] : nil
    }

    /// Number of `<h2>` elements, empty ones included.
    var anzahlHauptueberschriften: Int {
        HTMLFragment(html).elemente("h2").count
    }

    /// Whether the slide has an `<h1>`; that belongs to the page in the export.
    var hatSeitenueberschrift: Bool {
        !HTMLFragment(html).elemente("h1").isEmpty
    }
}
