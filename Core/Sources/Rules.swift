import Foundation

// The individual rules of the Regelwerk: the automatically checkable part of WCAG 2.1 AA.
// The rule „Kontrast im Theme“ (Kontrast) is in ThemeRegeln.swift because it checks the Theme. The numbers have no gaps (ADR 0033).

/// Rule „Folientitel“: every Slide has a Folientitel (<h2>); several are only a hint (WCAG 2.4.6, 1.3.1).
struct SlideTitleRule: Rule {
    let id = RuleID.slideTitle

    func check(_ slide: Slide) -> [Finding] {
        // No title is a violation; several <h2> are not an error under WCAG, only a hint (ADR 0040).
        let labeled = HTMLFragment(slide.html).elements("h2").filter { !$0.normalizedText.isEmpty }.count
        guard labeled > 0 else {
            return [finding(slide, L("The slide has no slide title. Add exactly one non-empty <h2> – if it should not be visible (e.g. for a quote), as <h2 class=\"visually-hidden\">."))]
        }
        guard slide.countMainHeadings > 1 else { return [] }
        return [finding(slide, L("The slide has more than one <h2>. One per slide is recommended as the slide title; further sections can be structured as <h3> below it."), step: .toCheck)]
    }
}

/// Rule „Überschriftenebenen“: slides start at <h2>, headings do not skip a level (WCAG 1.3.1).
struct HeadingsRule: Rule {
    let id = RuleID.headings
    var standardStep: Finding.Step { .toCheck }

    func check(_ slide: Slide) -> [Finding] {
        let levels = HTMLFragment(slide.html).allElements.compactMap { element -> Int? in
            guard element.name.count == 2, element.name.first == "h",
                  let layer = element.name.last?.wholeNumberValue, (1...6).contains(layer) else { return nil }
            return layer
        }
        // The <h1> belongs to the page in the export (ADR 0035); slides start at <h2>.
        if levels.contains(1) {
            return [finding(slide, L("The slide contains an <h1>. It belongs to the page in the export: use <h2> for the slide title and <h3> below it."))]
        }
        var previous = 2
        for layer in levels {
            if layer > previous + 1 {
                return [finding(slide,
                    L("An <h\(String(previous))> is followed by an <h\(String(layer))>. Headings must not skip a level."))]
            }
            previous = layer
        }
        return []
    }
}

/// Rule „Textalternativen“: every image has an alt attribute – a text alternative, or alt="" for purely decorative images (WCAG 1.1.1).
struct TextAlternativeRule: Rule {
    let id = RuleID.textAlternative

    func check(_ slide: Slide) -> [Finding] {
        let fragment = HTMLFragment(slide.html)
        var findings: [Finding] = []

        for image in fragment.elements("img") {
            let source = image.attribute("src").map { " (\($0))" } ?? ""
            guard let alt = image.attribute("alt") else {
                findings.append(finding(slide, L("Image\(source) has no text alternative. Add an alt attribute.")))
                continue
            }
            // In HTML, alt="" means „decorative“ (implicit role presentation) – no Befund.
            // Whitespace only is not an empty alt, though, but usually a mistake.
            if !alt.isEmpty, alt.normalized.isEmpty {
                findings.append(finding(slide,
                    L("Image\(source) has a text alternative made only of spaces. Describe it, or write alt=\"\" for a purely decorative image.")))
            }
        }

        for graphic in fragment.elements("svg") where !graphic.isExplicitlyDecorative {
            let label = graphic.attribute("aria-label")?.normalized ?? ""
            let title = graphic.children("title").first?.normalizedText ?? ""
            if label.isEmpty && title.isEmpty && graphic.attribute("aria-labelledby") == nil {
                findings.append(finding(slide,
                    L("SVG graphic without text alternative. Add <title> or aria-label, or mark it as decorative with aria-hidden=\"true\".")))
            }
        }
        return findings
    }
}

/// Rule „Sprache“: the deck has a valid language; language changes in slides are validly marked up (WCAG 3.1.1, 3.1.2).
struct LanguageRule: Rule {
    let id = RuleID.language

    func checkDeck(_ deck: Deck) -> [Finding] {
        guard !Self.isValid(deck.language) else { return [] }
        let message = deck.language.normalized.isEmpty
            ? L("The deck has no language. Set a language such as “de” or “en”.")
            : L("“\(deck.language)” is not a valid language tag. Use e.g. “de”, “en” or “de-AT”.")
        return [Finding(rule: id, slideID: nil, message: message)]
    }

    func check(_ slide: Slide) -> [Finding] {
        HTMLFragment(slide.html).allElements
            .compactMap { $0.attribute("lang") }
            .filter { !Self.isValid($0) }
            .map { finding(slide, L("“\($0)” is not a valid language tag in the lang attribute. Use e.g. “en”.")) }
    }

    /// Form of a BCP-47 language tag: primary language of 2–3 letters, optionally further parts.
    static func isValid(_ language: String) -> Bool {
        language.wholeMatch(of: /[A-Za-z]{2,3}(-[A-Za-z0-9]{1,8})*/) != nil
    }
}

/// Rule „Linktexte“: links have a meaningful text (WCAG 2.4.4).
struct LinkRule: Rule {
    let id = RuleID.links
    var standardStep: Finding.Step { .toCheck }

    private static let generic: Set<String> = [
        "hier", "klick hier", "hier klicken", "mehr", "mehr erfahren", "weiter", "weiterlesen", "link",
        "here", "click here", "more", "read more", "learn more", "next", "this",
    ]

    func check(_ slide: Slide) -> [Finding] {
        HTMLFragment(slide.html).elements("a")
            .filter { $0.attribute("href") != nil }
            .compactMap { link -> Finding? in
                let name = Self.accessibleName(link)
                if name.isEmpty {
                    return finding(slide, L("Link without text. Give the link a text that describes its destination."))
                }
                if Self.generic.contains(name.lowercased()) {
                    return finding(slide, L("The link text “\(name)” says nothing about the destination. Describe where the link goes."))
                }
                if Self.isURL(name) {
                    return finding(slide, L("The link text is a bare URL. Describe where the link goes instead."))
                }
                return nil
            }
    }

    /// Simplified computation of the accessible name: aria-label, otherwise text plus the alt texts of contained images.
    static func accessibleName(_ link: HTMLElement) -> String {
        if let label = link.attribute("aria-label")?.normalized, !label.isEmpty {
            return label
        }
        let imageTexts = link.descendants("img").compactMap { $0.attribute("alt") }
        return ([link.text] + imageTexts).joined(separator: " ").normalized
    }

    static func isURL(_ text: String) -> Bool {
        let lowercase = text.lowercased()
        return lowercase.hasPrefix("http://") || lowercase.hasPrefix("https://") || lowercase.hasPrefix("www.")
    }
}

/// Rule „Tabellenköpfe“: data tables have header cells (WCAG 1.3.1).
struct TablesRule: Rule {
    let id = RuleID.tables

    func check(_ slide: Slide) -> [Finding] {
        HTMLFragment(slide.html).elements("table")
            .filter { !$0.isExplicitlyDecorative && $0.descendants("th").isEmpty }
            .map { _ in finding(slide, L("Table without header cells. Mark column or row headers with <th>.")) }
    }
}

/// Rule „Tabellen mit Namen“: data tables have a caption (WCAG 1.3.1). Only a hint (ADR 0057).
struct TablesNamesRule: Rule {
    let id = RuleID.tablesNames
    var standardStep: Finding.Step { .toCheck }

    func check(_ slide: Slide) -> [Finding] {
        HTMLFragment(slide.html).elements("table")
            .filter { table in
                guard !table.isExplicitlyDecorative else { return false }
                let caption = table.descendants("caption").contains { !$0.normalizedText.isEmpty }
                let aria = ["aria-label", "aria-labelledby"].contains { !(table.attribute($0) ?? "").normalized.isEmpty }
                return !caption && !aria
            }
            .map { table in
                let isChart = (table.attribute("class") ?? "").split(separator: " ").contains { $0.hasPrefix("chart-") }
                return finding(slide, isChart
                    ? L("Chart without a title. Add a <caption> to the table; it is the chart's title.")
                    : L("Table without a name. Add a <caption> or an aria-label so screen readers say what it is about."))
            }
    }
}

/// Rule „Bewegung“: animations respect reduced motion (WCAG 2.2.2, 2.3.3).
struct MotionRule: Rule {
    let id = RuleID.motion
    var standardStep: Finding.Step { .toCheck }

    private static var motion: Regex<(Substring, Substring, Substring)> {
        /(?i)(^|[\s;{])(animation|transition)\s*:/
    }

    func check(_ slide: Slide) -> [Finding] {
        let fragment = HTMLFragment(slide.html)
        var findings: [Finding] = []

        if !fragment.elements("marquee").isEmpty {
            findings.append(finding(slide, L("Scrolling text (<marquee>) cannot be paused. Use static text."), step: .violation))
        }

        if !fragment.elements("blink").isEmpty {
            findings.append(finding(slide, L("Blinking text (<blink>) cannot be stopped. Use static text."), step: .violation))
        }

        // Motion is a hint (ADR 0040): in a talk the audience cannot turn it off.
        let css = (fragment.elements("style").map(\.text) + fragment.allElements.compactMap { $0.attribute("style") })
            .joined(separator: "\n")
        if css.contains(Self.motion) || css.localizedCaseInsensitiveContains("@keyframes") {
            findings.append(finding(slide,
                L("The slide moves (animation, transition or @keyframes). In a talk the audience cannot turn the motion off. Note: nothing moves by itself for longer than 5 seconds, nothing flashes more than three times a second, and whatever moves is also readable without motion. In the HTML export the app turns motion off when the system reports “Reduce motion”.")))
        }
        return findings
    }
}

/// Rule „Hintergrund“: the background of a slide is a property of its own (ADR 0012). A background image works on every slide;
/// a box or veil secures the contrast (ADR 0015).
/// For color and gradient, a font color group of the Theme must suffice at every point.
struct BackgroundRule: Rule {
    let id = RuleID.background

    func check(_ slide: Slide) -> [Finding] {
        var findings: [Finding] = []
        let inHTML = HTMLFragment(slide.html).elements("img")
            .contains { ($0.attribute("class") ?? "").split(separator: " ").contains("background") }
        if inHTML {
            findings.append(finding(slide, L("A background image does not belong in the slide’s HTML: set it in the “Background” tab (agent: tool background_set) and remove the <img class=\"background\">."), step: .toCheck))
        }
        guard let background = slide.background else { return findings }
        if !background.hasValidColors {
            findings.append(finding(slide, L("The background has an invalid color (\(background.colors.joined(separator: ", "))). Opaque colors such as #1b1b1f are allowed.")))
        }
        return findings
    }

    func checkDeck(_ deck: Deck) -> [Finding] {
        deck.slides.compactMap { slide in
            guard let h = slide.background, h.kind != .image, h.hasValidColors,
                  h.fontColors(for: deck.theme) == nil else { return nil }
            let value = h.contrast(for: deck.theme).map { String(format: "%.2f", $0) } ?? "–"
            return finding(slide, h.kind == .gradient
                ? L("The text may not be readable everywhere on the gradient. Check yourself whether it is easy to read, or choose lighter or darker colors.")
                : L("No text color of the theme has enough contrast on the background (at best \(value) : 1); 4.5 : 1 is required for text and 3 : 1 for headings. Choose a lighter or darker color."), step: h.kind == .gradient ? .toCheck : .violation)
        }
    }
}

/// Rule „Videos“: videos exactly per WCAG 2.1 AA (ADR 0014) – controls, no autoplay with sound,
/// with sound captions and a statement on audio description, without sound a description.
struct VideoRule: Rule {
    let id = RuleID.video
    var standardStep: Finding.Step { .toCheck }

    func check(_ slide: Slide) -> [Finding] {
        let fragment = HTMLFragment(slide.html)
        let shapes = fragment.elements("figure")
        var findings: [Finding] = []
        for video in fragment.elements("video") {
            let source = video.attribute("src").map { " (\($0))" } ?? ""
            let withoutTone = video.attribute("muted") != nil
            if video.attribute("controls") == nil {
                findings.append(finding(slide, L("Video\(source) has no controls. Add controls so it can be started and paused with the keyboard.")))
            }
            if video.attribute("autoplay") != nil, !withoutTone {
                findings.append(finding(slide, L("Video\(source) starts by itself with sound. Remove autoplay, or set muted if it has no sound.")))
            }
            if withoutTone {
                let imageCaption = shapes.contains { figure in
                    figure.descendants("video").contains { $0 === video }
                        && figure.children("figcaption").contains { !$0.normalizedText.isEmpty }
                }
                let described = !(video.attribute("aria-describedby") ?? "").trimmingCharacters(in: .whitespaces).isEmpty
                if !imageCaption && !described {
                    findings.append(finding(slide, L("Video\(source) without sound needs a description of what is shown: <figcaption> in a <figure> or aria-describedby.")))
                }
            } else {
                let subtitle = video.children("track").contains {
                    $0.attribute("kind")?.lowercased() == "captions" && !($0.attribute("src") ?? "").isEmpty
                }
                if !subtitle {
                    findings.append(finding(slide, L("Video\(source) with sound needs captions: <track kind=\"captions\" src=\"medien/….vtt\">. If it has no sound, set muted.")))
                }
                if !["not-needed", "included"].contains(video.attribute("data-audio-description") ?? "") {
                    findings.append(finding(slide, L("State whether video\(source) needs an audio description: data-audio-description=\"not-needed\" (the picture shows nothing you cannot hear) or \"included\" (part of the sound).")))
                }
            }
        }
        return findings
    }
}

/// Rule „Folienart“: the Folienart is a property of the slide; its wrapper does not belong in the HTML (ADR 0016).
struct SlideTypeRule: Rule {
    let id = RuleID.slideType
    var standardStep: Finding.Step { .toCheck }

    func check(_ slide: Slide) -> [Finding] {
        let classes = Set(HTMLFragment(slide.html).allElements.flatMap { ($0.attribute("class") ?? "").split(separator: " ").map(String.init) })
        let found = SlideType.allCases.filter { $0.className.map(classes.contains) ?? false }
        return found.map { kind in
            finding(slide, L("The slide type “\(kind.name)” is set as a class in the HTML. Choose it as the slide type of the slide and remove the wrapper (agent: tool slide_type_set)."))
        }
    }
}

/// Rule „Text auf Bild“: text on an unmodified background image – without dimming and without a box – always gets a
/// hint to check the contrast yourself (ADR 0029): the app sees only a grid of the image, not gradients, shadows or
/// the spot where the text sits. The hint names no value. The app never switches silently.
struct TextOnImageRule: Rule {
    let id = RuleID.textOnImage
    var standardStep: Finding.Step { .toCheck }

    func checkDeck(_ deck: Deck) -> [Finding] {
        deck.slides.compactMap { slide -> Finding? in
            guard deck.textColorOnImage(for: slide) != nil else { return nil }
            if slide.effectiveSlideType != .standard, slide.titleInBox { return nil }
            return finding(slide, L("Check yourself whether the text on the image is easy to read: the app cannot judge this reliably at every spot. If in doubt, choose Soften image, Title in a box or a different text color on image."))
        }
    }
}

