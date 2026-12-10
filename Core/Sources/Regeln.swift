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
            return [finding(slide, L("Die Slide hat keinen Folientitel. Füge genau eine nicht-leere <h2> hinzu – soll er nicht zu sehen sein (z. B. bei einem Zitat), als <h2 class=\"visually-hidden\">."))]
        }
        guard slide.countMainHeadings > 1 else { return [] }
        return [finding(slide, L("Die Folie hat mehr als eine <h2>. Empfohlen ist eine pro Folie als Folientitel; weitere Abschnitte lassen sich als <h3> darunter gliedern."), step: .toCheck)]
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
            return [finding(slide, L("Die Slide enthält eine <h1>. Sie gehört der Seite im Export: Nimm <h2> für den Folientitel und <h3> darunter."))]
        }
        var previous = 2
        for layer in levels {
            if layer > previous + 1 {
                return [finding(slide,
                    L("Auf eine <h\(String(previous))> folgt eine <h\(String(layer))>. Überschriften dürfen keine Ebene überspringen."))]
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
                findings.append(finding(slide, L("Bild\(source) ohne Textalternative. Ergänze ein alt-Attribut.")))
                continue
            }
            // In HTML, alt="" means „decorative“ (implicit role presentation) – no Befund.
            // Whitespace only is not an empty alt, though, but usually a mistake.
            if !alt.isEmpty, alt.normalized.isEmpty {
                findings.append(finding(slide,
                    L("Bild\(source) hat eine Textalternative nur aus Leerzeichen. Beschreibe es, oder schreibe alt=\"\" für ein rein dekoratives Bild.")))
            }
        }

        for graphic in fragment.elements("svg") where !graphic.isExplicitlyDecorative {
            let label = graphic.attribute("aria-label")?.normalized ?? ""
            let title = graphic.children("title").first?.normalizedText ?? ""
            if label.isEmpty && title.isEmpty && graphic.attribute("aria-labelledby") == nil {
                findings.append(finding(slide,
                    L("SVG-Grafik ohne Textalternative. Ergänze <title> oder aria-label, oder markiere sie mit aria-hidden=\"true\" als dekorativ.")))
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
            ? L("Das Deck hat keine Sprache. Lege eine Sprache wie „de“ oder „en“ fest.")
            : L("„\(deck.language)“ ist keine gültige Sprachangabe. Verwende z. B. „de“, „en“ oder „de-AT“.")
        return [Finding(rule: id, slideID: nil, message: message)]
    }

    func check(_ slide: Slide) -> [Finding] {
        HTMLFragment(slide.html).allElements
            .compactMap { $0.attribute("lang") }
            .filter { !Self.isValid($0) }
            .map { finding(slide, L("„\($0)“ ist keine gültige Sprachangabe im lang-Attribut. Verwende z. B. „en“.")) }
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
                    return finding(slide, L("Link ohne Text. Gib dem Link einen Text, der sein Ziel beschreibt."))
                }
                if Self.generic.contains(name.lowercased()) {
                    return finding(slide, L("Der Linktext „\(name)“ sagt nichts über das Ziel. Beschreibe, wohin der Link führt."))
                }
                if Self.isURL(name) {
                    return finding(slide, L("Der Linktext ist eine nackte URL. Beschreibe stattdessen, wohin der Link führt."))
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
            .map { _ in finding(slide, L("Tabelle ohne Kopfzellen. Kennzeichne Spalten- oder Zeilenköpfe mit <th>.")) }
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
                    ? L("Diagramm ohne Titel. Setze eine <caption> in die Tabelle, sie ist der Titel des Diagramms.")
                    : L("Tabelle ohne Namen. Setze eine <caption> oder ein aria-label, damit Screenreader sagen, worum es geht."))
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
            findings.append(finding(slide, L("Laufschrift (<marquee>) lässt sich nicht anhalten. Verwende statischen Text."), step: .violation))
        }

        if !fragment.elements("blink").isEmpty {
            findings.append(finding(slide, L("Blinkender Text (<blink>) lässt sich nicht anhalten. Verwende statischen Text."), step: .violation))
        }

        // Motion is a hint (ADR 0040): in a talk the audience cannot turn it off.
        let css = (fragment.elements("style").map(\.text) + fragment.allElements.compactMap { $0.attribute("style") })
            .joined(separator: "\n")
        if css.contains(Self.motion) || css.localizedCaseInsensitiveContains("@keyframes") {
            findings.append(finding(slide,
                L("Die Folie bewegt sich (animation, transition oder @keyframes). Im Vortrag kann das Publikum die Bewegung nicht abschalten. Beachte: Nichts bewegt sich von selbst länger als 5 Sekunden, nichts blitzt öfter als dreimal pro Sekunde, und was sich bewegt, steht auch ohne Bewegung lesbar da. Im HTML-Export schaltet die App Bewegung ab, wenn das System „Bewegung reduzieren“ meldet.")))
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
            findings.append(finding(slide, L("Ein Hintergrundbild gehört nicht ins HTML der Folie: Setze es im Reiter „Hintergrund“ (Agent: Werkzeug background_set) und entferne das <img class=\"background\">."), step: .toCheck))
        }
        guard let background = slide.background else { return findings }
        if !background.hasValidColors {
            findings.append(finding(slide, L("Der Hintergrund hat eine ungültige Farbe (\(background.colors.joined(separator: ", "))). Erlaubt sind deckende Farben wie #1b1b1f.")))
        }
        return findings
    }

    func checkDeck(_ deck: Deck) -> [Finding] {
        deck.slides.compactMap { slide in
            guard let h = slide.background, h.kind != .image, h.hasValidColors,
                  h.fontColors(for: deck.theme) == nil else { return nil }
            let value = h.contrast(for: deck.theme).map { String(format: "%.2f", $0) } ?? "–"
            return finding(slide, h.kind == .gradient
                ? L("Der Text ist auf dem Verlauf womöglich nicht überall lesbar. Prüfe selbst, ob er gut lesbar ist, oder wähle hellere oder dunklere Farben.")
                : L("Auf dem Hintergrund erreicht keine Schriftfarbe des Themes genug Kontrast (bestenfalls \(value) : 1); nötig sind 4,5 : 1 für Text und 3 : 1 für Überschriften. Wähle eine hellere oder dunklere Farbe."), step: h.kind == .gradient ? .toCheck : .violation)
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
                findings.append(finding(slide, L("Video\(source) ohne Bedienelemente. Ergänze controls, damit es sich mit der Tastatur starten und anhalten lässt.")))
            }
            if video.attribute("autoplay") != nil, !withoutTone {
                findings.append(finding(slide, L("Video\(source) startet mit Ton von selbst. Entferne autoplay oder setze muted, wenn es keinen Ton hat.")))
            }
            if withoutTone {
                let imageCaption = shapes.contains { figure in
                    figure.descendants("video").contains { $0 === video }
                        && figure.children("figcaption").contains { !$0.normalizedText.isEmpty }
                }
                let described = !(video.attribute("aria-describedby") ?? "").trimmingCharacters(in: .whitespaces).isEmpty
                if !imageCaption && !described {
                    findings.append(finding(slide, L("Video\(source) ohne Ton braucht eine Beschreibung, was zu sehen ist: <figcaption> in einer <figure> oder aria-describedby.")))
                }
            } else {
                let subtitle = video.children("track").contains {
                    $0.attribute("kind")?.lowercased() == "captions" && !($0.attribute("src") ?? "").isEmpty
                }
                if !subtitle {
                    findings.append(finding(slide, L("Video\(source) mit Ton braucht Untertitel: <track kind=\"captions\" src=\"medien/….vtt\">. Hat es keinen Ton, setze muted.")))
                }
                if !["not-needed", "included"].contains(video.attribute("data-audio-description") ?? "") {
                    findings.append(finding(slide, L("Gib für Video\(source) an, ob es eine Audiodeskription braucht: data-audio-description=\"not-needed\" (das Bild zeigt nichts, was man nicht hört) oder \"included\" (im Ton enthalten).")))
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
            finding(slide, L("Die Folienart „\(kind.name)“ steht als Klasse im HTML. Wähle sie als Folienart der Folie und entferne die Hülle (Agent: Werkzeug slide_type_set)."))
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
            return finding(slide, L("Prüfe selbst, ob der Text auf dem Bild gut lesbar ist: Die App kann das nicht an jeder Stelle sicher beurteilen. Wähle im Zweifel Bild abschwächen, Titel im Kasten oder eine andere Textfarbe auf Bild."))
        }
    }
}

