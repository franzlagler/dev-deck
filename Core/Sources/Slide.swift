/// A single slide of a deck, stored as an HTML fragment.
public struct Slide: Identifiable, Equatable, Sendable {
    public let id: String
    public var html: String
    /// Speaker notes: only for the presenter, not slide content (own file in the package).
    public var notes: String
    /// The slide's own background (own file in the package); `nil` means „as in the Theme“ (ADR 0012).
    public var background: Background?
    /// Standard, Titelfolie, Section or Statement – the scaffold wraps the content (ADR 0016).
    public var slideType: SlideType
    /// Dim image (ADR 0029); `nil` means „as in the Theme“.
    public var imageFade: Bool?
    /// Text color on an unmodified image (ADR 0029); `nil` means „as in the Theme“.
    public var imageTextColor: ImageTextColor?
    /// Overrides Gestaltungsoptionen of the Theme for this slide (ADR 0054): key of the option → value. Anything not set counts as
    /// „as in the Theme“. Only options of the slide's Folienart are valid; `wirksamesFormat` filters out the rest.
    public var design: [String: String]

    public init(id: String, html: String, notes: String = "", background: Background? = nil, slideType: SlideType = .standard,
                imageFade: Bool? = nil, imageTextColor: ImageTextColor? = nil, design: [String: String] = [:]) {
        self.id = id
        self.html = html
        self.notes = notes
        self.background = background
        self.slideType = slideType
        self.imageFade = imageFade
        self.imageTextColor = imageTextColor
        self.design = design
    }

    /// The valid overrides: only options of the Folienart, with a value from their choices (ADR 0054).
    public var effectiveFormat: [String: String] {
        let allowed = Dictionary(uniqueKeysWithValues: DesignSchema.overridable(for: effectiveSlideType).map { ($0.name, $0) })
        return design.filter { name, value in allowed[name].map { DesignSchema.valid(value, for: $0) } ?? false }
    }

    /// Title in the box (ADR 0029): the slide's content is a single element with the class `box`.
    public var titleInBox: Bool {
        let elements = HTMLFragment(html).root.childrenNode.compactMap { k -> HTMLElement? in
            if case .element(let e) = k { return e } else { return nil }
        }
        guard elements.count == 1 else { return false }
        return (elements[0].attribute("class") ?? "").split(separator: " ").contains("box")
    }

    /// Sets or removes the box: a single `<hgroup>` gets the class `box`, otherwise all the
    /// content goes into a `<div class="box">`; removing does the reverse.
    public func withTitleInBox(_ an: Bool) -> Slide {
        var new = self
        guard an != titleInBox else { return new }
        let trimmed = html.trimmingCharacters(in: .whitespacesAndNewlines)
        if an {
            let onlyHgroup = trimmed.hasPrefix("<hgroup") && trimmed.hasSuffix("</hgroup>")
                && trimmed.components(separatedBy: "<hgroup").count == 2
            if onlyHgroup, let end = trimmed.firstIndex(of: ">") {
                let tag = String(trimmed[..<end])
                let withClassName = tag.contains("class=\"")
                    ? tag.replacingOccurrences(of: "class=\"", with: "class=\"box ")
                    : tag + " class=\"box\""
                new.html = withClassName + String(trimmed[end...])
            } else {
                new.html = "<div class=\"box\">\n\(trimmed)\n</div>"
            }
        } else if let hits = trimmed.wholeMatch(of: /<div class="box">\n?(.*)\n?<\/div>/.dotMatchesNewlines()) {
            new.html = String(hits.1).trimmingCharacters(in: .newlines)
        } else if let end = trimmed.firstIndex(of: ">") {
            let tag = String(trimmed[..<end])
                .replacingOccurrences(of: #" class="box""#, with: "")
                .replacingOccurrences(of: "class=\"box ", with: "class=\"")
                .replacingOccurrences(of: " box\"", with: "\"")
            new.html = tag + String(trimmed[end...])
        }
        return new
    }

    /// Text of the Folientitel (`<h2>`, ADR 0035); `nil` if there is not exactly one non-empty one.
    public var slideTitle: String? {
        let title = HTMLFragment(html).elements("h2")
            .map(\.normalizedText)
            .filter { !$0.isEmpty }
        return title.count == 1 ? title[0] : nil
    }

    /// Number of `<h2>` elements, empty ones included.
    var countMainHeadings: Int {
        HTMLFragment(html).elements("h2").count
    }

    /// Whether the slide has an `<h1>`; that belongs to the page in the export.
    var hasPageHeading: Bool {
        !HTMLFragment(html).elements("h1").isEmpty
    }
}
