import Foundation

/// A WCAG 2.1 success criterion that rules of the rule set are based on.
public struct WCAGCriterion: Equatable, Sendable {
    public let number: String
    public let name: String
    /// A, AA or AAA. The app's benchmark is AA (EN 301 549); AAA appears only where a rule goes beyond that.
    public let step: String
    /// Explanation of the criterion at the W3C (in English). The app opens the link in the browser only on click (ADR 0032).
    public let url: URL

    init(_ number: String, _ name: String, _ step: String, _ page: String) {
        self.number = number
        self.name = name
        self.step = step
        self.url = URL(string: "https://www.w3.org/WAI/WCAG21/Understanding/\(page).html")!
    }

    static func criterion(_ number: String) -> WCAGCriterion {
        switch number {
        case "1.1.1": WCAGCriterion(number, L("Non-text Content"), "A", "non-text-content")
        case "1.2.1": WCAGCriterion(number, L("Audio-only and Video-only (Prerecorded)"), "A", "audio-only-and-video-only-prerecorded")
        case "1.2.2": WCAGCriterion(number, L("Captions (Prerecorded)"), "A", "captions-prerecorded")
        case "1.2.5": WCAGCriterion(number, L("Audio Description (Prerecorded)"), "AA", "audio-description-prerecorded")
        case "1.3.1": WCAGCriterion(number, L("Info and Relationships"), "A", "info-and-relationships")
        case "1.3.2": WCAGCriterion(number, L("Meaningful Sequence"), "A", "meaningful-sequence")
        case "1.3.3": WCAGCriterion(number, L("Sensory Characteristics"), "A", "sensory-characteristics")
        case "1.4.1": WCAGCriterion(number, L("Use of Color"), "A", "use-of-color")
        case "1.4.2": WCAGCriterion(number, L("Audio Control"), "A", "audio-control")
        case "1.4.3": WCAGCriterion(number, L("Contrast (Minimum)"), "AA", "contrast-minimum")
        case "1.4.5": WCAGCriterion(number, L("Images of Text"), "AA", "images-of-text")
        case "1.4.11": WCAGCriterion(number, L("Non-text Contrast"), "AA", "non-text-contrast")
        case "2.1.1": WCAGCriterion(number, L("Keyboard"), "A", "keyboard")
        case "2.2.2": WCAGCriterion(number, L("Pause, Stop, Hide"), "A", "pause-stop-hide")
        case "2.3.1": WCAGCriterion(number, L("Three Flashes or Below Threshold"), "A", "three-flashes-or-below-threshold")
        case "2.3.3": WCAGCriterion(number, L("Animation from Interactions"), "AAA", "animation-from-interactions")
        case "2.4.2": WCAGCriterion(number, L("Page Titled"), "A", "page-titled")
        case "2.4.4": WCAGCriterion(number, L("Link Purpose (In Context)"), "A", "link-purpose-in-context")
        case "2.4.6": WCAGCriterion(number, L("Headings and Labels"), "AA", "headings-and-labels")
        case "3.1.1": WCAGCriterion(number, L("Language of Page"), "A", "language-of-page")
        case "3.1.2": WCAGCriterion(number, L("Language of Parts"), "AA", "language-of-parts")
        default: preconditionFailure("Kriterium \(number) fehlt")
        }
    }
}

/// Topic of a rule: how the rules page groups it (ADR 0034).
public enum RuleGroup: String, CaseIterable, Sendable {
    case structure, imagesAndMedia, colorAndContrast, languageAndLinks

    public var name: String {
        let name = switch self {
        case .structure: "Structure"
        case .imagesAndMedia: "Images and media"
        case .colorAndContrast: "Color and contrast"
        case .languageAndLinks: "Language and links"
        }
        return Localization.display(name)
    }

    public var symbol: String {
        switch self {
        case .structure: "doc.text"
        case .imagesAndMedia: "photo.on.rectangle"
        case .colorAndContrast: "circle.lefthalf.filled"
        case .languageAndLinks: "globe"
        }
    }
}

/// How far the app checks a rule itself (ADR 0034). Not the same as the level of a finding.
public enum CheckType: String, Sendable {
    /// The app checks fully and produces findings.
    case automatically
    /// The app checks part of it; the rest is up to the user.
    case partially
    /// No finding: the rule is there as guidance.
    case themselves

    public var name: String {
        let name = switch self {
        case .automatically: "Checked automatically"
        case .partially: "Partly checked"
        case .themselves: "Check yourself"
        }
        return Localization.display(name)
    }
}

/// A rule in words for users: what is checked, how to fix a finding, and which WCAG criteria stand behind it.
public struct RuleInfo: Sendable {
    /// Stable even if the number shifts; appears in the JSON for the agent.
    public let identifier: String
    /// The check in the rule set; `nil` for rules for self-checking.
    public let id: RuleID?
    /// SF Symbol of the rule in the list (like the groups of the class reference).
    public let symbol: String
    public let group: RuleGroup
    public let checkType: CheckType
    public let title: String
    public let check: String
    public let fix: String
    /// Levels of this rule's findings (ADR 0031); empty for rules for self-checking.
    public let steps: [Finding.Step]
    /// Empty for rules the app specifies itself (e.g. the slide type).
    public let criteria: [WCAGCriterion]
}

/// All rules for users, ordered by topic. Rules have no numbers, but titles and a stable identifier (ADR 0034).
public enum RuleCatalog {
    /// The rules that users see on the rules page and the agent sees in `regeln_lesen`.
    public static var all: [RuleInfo] { info(entries().filter { !$0.`internal` }) }

    /// Whether the rule appears on the rules page. Findings of the others do not link there.
    public static func isListed(_ id: RuleID) -> Bool { all.contains { $0.identifier == id.rawValue } }

    private static func info(_ entries: [Entry]) -> [RuleInfo] {
        entries.map { e in
            RuleInfo(identifier: e.identifier, id: e.id, symbol: symbols[e.identifier] ?? "checklist", group: e.group, checkType: e.checkType,
                      title: e.title, check: e.check, fix: e.fix, steps: e.steps,
                      criteria: e.criteria.map(WCAGCriterion.criterion))
        }
    }

    private static let symbols: [String: String] = [
        "slideTitle": "textformat", "headings": "list.bullet.indent", "paragraphs": "paragraphsign",
        "buildingBlocks": "square.stack.3d.up", "tables": "tablecells", "tables-names": "tablecells.badge.ellipsis", "empty-elements": "rectangle.dashed", "charts": "chart.bar", "empty-headings": "textformat.size",
        "readingOrder": "arrow.up.arrow.down", "descriptive-titles": "text.badge.checkmark",
        "textAlternative": "photo", "text-alternative-quality": "text.below.photo",
        "chart-long-description": "chart.bar.doc.horizontal", "images-with-text": "textformat.abc", "video": "video",
        "contrast": "circle.lefthalf.filled", "token-colors": "paintpalette", "background": "photo.artframe",
        "text-on-image": "circle.lefthalf.striped.horizontal", "color-not-alone": "drop", "language": "globe",
        "links": "link", "motion": "figure.run", "flashing": "bolt",
        "slideType": "rectangle.3.group", "data-visualization": "chart.bar.xaxis",
    ]

    /// Also the internal rules, so that every finding has its title.
    public static func info(identifier: String) -> RuleInfo? {
        info(entries()).first { $0.identifier == identifier }
    }

    private struct Entry {
        let identifier: String, id: RuleID?, group: RuleGroup, checkType: CheckType
        let title: String, check: String, fix: String, steps: [Finding.Step], criteria: [String]
        /// Checked by the app, but not on the rules page.
        var `internal` = false
    }

    private static func checked(_ id: RuleID, _ group: RuleGroup, _ title: String, _ check: String,
                                 _ fix: String, _ criteria: [String],
                                 steps: [Finding.Step] = [.violation], kind: CheckType = .automatically) -> Entry {
        Entry(identifier: id.rawValue, id: id, group: group, checkType: kind, title: title, check: check,
                fix: fix, steps: steps, criteria: criteria)
    }

    /// The app checks only part of the rule.
    private static func partially(_ id: RuleID, _ group: RuleGroup, _ title: String, _ check: String,
                                  _ fix: String, _ criteria: [String],
                                  steps: [Finding.Step] = [.violation]) -> Entry {
        checked(id, group, title, check, fix, criteria, steps: steps, kind: .partially)
    }

    private static func themselves(_ identifier: String, _ group: RuleGroup, _ title: String, _ check: String,
                               _ fix: String, _ criteria: [String]) -> Entry {
        Entry(identifier: identifier, id: nil, group: group, checkType: .themselves, title: title, check: check,
                fix: fix, steps: [], criteria: criteria)
    }

    // The order here is the order and numbering on the rules page.
    private static func entries() -> [Entry] { [
        // Structure
        checked(.slideTitle, .structure, L("Slide title"),
                 L("Every slide has exactly one non-empty <h2> as its title. If it is missing, that is a violation. Several <h2> on a slide do not violate WCAG but are semantically not correct; so there is only a notice for it."),
                 L("Use exactly one <h2> for the title, further sections as <h3>. If it should not be visible, use <h2 class=\"visually-hidden\">."), ["2.4.6", "1.3.1"], steps: [.violation, .toCheck]),
        checked(.headings, .structure, L("Heading levels"),
                 L("Headings do not skip a level: an <h2> is followed by an <h3>, not an <h4>. An <h1> is never in a slide, it is set separately in the export. WCAG does not explicitly forbid jumps, but they make navigation with a screen reader considerably harder; so there is a notice for it."),
                 L("Add the missing level or choose a lower one. Use an <h2> for the title or an <h3> below it instead of an <h1>."), ["1.3.1"], steps: [.toCheck]),
        partially(.paragraphs, .structure, L("Paragraphs and lists"),
                 L("Every paragraph belongs in its own <p>; only then do screen readers recognize the structure. The app reports text that is directly in a <div> or <span>, and paragraphs separated with <br><br>. Because it cannot tell whether they are really paragraphs, this is only a notice. Lists belong in a <ul> or <ol>; you check that yourself."),
                 L("Put the text in a <p> and do not separate paragraphs with <br><br>. Turn lists into real lists."), ["1.3.1"], steps: [.toCheck]),
        checked(.tables, .structure, L("Table headers"),
                 L("Every table and every element based on a table (matrix, comparison, chart) needs header cells (<th>) so that screen readers can match rows and columns. The app checks whether there are header cells, not whether they are assigned correctly."),
                 L("Mark column or row headers with <th>."), ["1.3.1"]),
        checked(.tablesNames, .structure, L("Tables with names"),
                 L("Every table, and every element based on a table, has a name: a <caption> with text, an aria-label or an aria-labelledby. For a chart, the <caption> is its title. The app cannot judge whether the name is meaningful; if it is missing, that is a hint."),
                 L("Add a <caption> as the first child of the table."), ["1.3.1"], steps: [.toCheck]),
        checked(.emptyHeadings, .structure, L("Empty headings"),
                 L("Every heading (<h2> to <h6>) contains text or an image with alternative text. Even an empty heading appears in the heading navigation for screen readers, without its purpose being apparent."),
                 L("Fill in the heading or remove it."), ["1.3.1", "2.4.6"]),
        checked(.emptyElements, .structure, L("Empty paragraphs"),
                 L("Every paragraph contains text or an image. Paragraph elements are not used for visual spacing. This is not an explicit WCAG violation, but an accessibility best practice."),
                 L("Remove the empty paragraph. Classes and spacing from the theme provide the space."), ["1.3.1"], steps: [.toCheck]),
        themselves("data-visualization", .structure, L("Data visualizations as tables"),
                 L("Data visualizations (chart, matrix, comparison) are best represented semantically as tables; the class then only sets the presentation. This way the data stays a structure for screen readers. This is not a WCAG requirement, but an accessibility best practice."),
                 L("Write the data as a table with <caption> and header cells and choose the presentation with a class, for example chart-bar or matrix."), ["1.3.1"]),
        partially(.readingOrder, .structure, L("Reading order"),
                 L("The order in the HTML is the reading order. The app reports CSS that visually moves content, for example position: absolute or order; whether the order is still right then, it cannot judge, so there is a notice for it. The push-… classes only change the look, the order in the HTML stays the reading order."),
                 L("Write the HTML in the order it should be read and do not rearrange anything with CSS."), ["1.3.2"], steps: [.toCheck]),
        themselves("descriptive-titles", .structure, L("Descriptive titles"),
               L("The slide title says what the slide is about. Anyone navigating the slides with a screen reader decides from the title whether to keep reading."),
               L("Phrase the title as a statement or topic, for example “Fewer callbacks with async/await” instead of “Slide 3” or “Next”."), ["2.4.6"]),
        // Images and media
        checked(.textAlternative, .imagesAndMedia, L("Text alternatives"),
                 L("Every image has an alt attribute with a description; a purely decorative image has alt=\"\". An SVG graphic has <title>, aria-label or aria-labelledby or is marked as decorative with aria-hidden=\"true\"."),
                 L("For an image, add a description in the alt attribute; for an SVG graphic, add a <title> or aria-label. If it is only decoration, set alt=\"\" or aria-hidden=\"true\"."), ["1.1.1"]),
        partially(.textAlternativeQuality, .imagesAndMedia, L("Good alternative texts"),
                 L("A good alternative text describes what the image shows and what it is for. The app reports a text that starts with a filler phrase such as “Image of”, is a file name or is longer than 125 characters; anything longer belongs in a long description. Whether the text really describes the image well, it cannot judge, so there is a notice for it."),
                 L("Write briefly what the image shows and what it is for, without “Image of” in front."), ["1.1.1"], steps: [.toCheck]),
        themselves("chart-long-description", .imagesAndMedia, L("Complex images"),
               L("An image with a lot of information, such as an infographic, a schematic or a chart as an image, needs a detailed description in words in addition to the short alternative text, which fully conveys its content."),
               L("Describe the message of the image, its parts and the most important values as text, for example in the caption (<figcaption>) or in the slide text."), ["1.1.1"]),
        themselves("images-with-text", .imagesAndMedia, L("Text as text, not as an image"),
               L("Text is text on the slide, not in an image: it can then be enlarged, copied and read aloud. This applies especially to code, which is inserted as a code block instead of a screenshot. Logos are the exception."),
               L("Write the text into the HTML and code into a code block."), ["1.4.5"]),
        checked(.video, .imagesAndMedia, L("Videos"),
                 L("Every video has controls (controls) and does not start with sound on its own. With sound it needs captions (<track kind=\"captions\">) and the statement whether an audio description is needed (data-audio-description): a description of what can only be seen. Without sound (muted) it needs a description in a <figcaption> or with aria-describedby. Whether captions and description match the video, the app cannot judge, so there is a notice for it."),
                 L("Add controls, captions or the description, as the finding states."), ["2.1.1", "1.4.2", "1.2.2", "1.2.1", "1.2.5"], steps: [.toCheck]),
        // Color and contrast
        checked(.contrast, .colorAndContrast, L("Contrast in the theme"),
                 L("The colors of the theme keep the minimum contrasts: 4.5 : 1 for text, 3 : 1 for large text such as headings and for borders, arrows, lines and chart colors. All color pairs of the theme are checked, for example text on background, links, accent and callouts. Colors that a slide sets itself are not known to this rule."),
                 L("Choose a lighter or darker color in the theme editor. The editor shows the contrast of each pair."), ["1.4.3", "1.4.11"]),
        checked(.tokenColors, .colorAndContrast, L("Colors from the theme"),
                 L("Colors in the slide come from the theme tokens, because only there does the app secure the contrast. A fixed color, for example #…, rgb() or a color name, in the style attribute, in a <style> block or in SVG it cannot check; so there is a notice for it."),
                 L("Use classes like muted or box, <mark> for emphasis, or var(--color-…). If the fixed color stays, check the contrast yourself (4.5 : 1 for text)."), ["1.4.3"], steps: [.toCheck]),
        checked(.background, .colorAndContrast, L("Background"),
                 L("The text on a slide’s background must stay legible at every point (4.5 : 1, 3 : 1 for headings)."),
                 L("Set the background in the “Background” tab and choose lighter or darker colors; for an image, choose Soften, Title in a box or another text color on image."), ["1.4.3"], steps: [.violation, .toCheck]),
        `internal`(partially(.textOnImage, .colorAndContrast, L("Text on image"),
                 L("A background image that is neither softened nor boxed always gets a notice to check the text contrast yourself. The notice states no figure."),
                 L("Choose Soften image, Title in a box or a different text color on image."), ["1.4.3"], steps: [.toCheck])),
        themselves("color-not-alone", .colorAndContrast, L("Color and position not as the only means"),
               L("Information, instructions and references do not depend on color, shape or position alone (“see the red column”, “in the box on the right”). Callouts and charts of the app have a second cue for this, an icon or the labeling of the values."),
               L("Name the item or its content instead of color or position, and add text, an icon or a pattern to the color."), ["1.3.3", "1.4.1"]),
        // Language and links
        checked(.language, .languageAndLinks, L("Language"),
                 L("The deck has a valid language so that screen readers choose the right pronunciation. Passages in another language have a valid lang attribute."),
                 L("Choose the language when exporting to HTML. Wrap every expression in another language in a <span lang=\"en\">."), ["3.1.1", "3.1.2"]),
        checked(.links, .languageAndLinks, L("Link texts"),
                 L("A good link text describes its destination, on its own or together with the surrounding sentence. “here”, “more” and bare URLs are not recommended. A link without text cannot be identified by screen readers."),
                 L("Write where the link leads, for example “To the WCAG specification” instead of “here”."), ["2.4.4"], steps: [.toCheck]),
        // Motion
        `internal`(checked(.motion, .structure, L("Motion"),
                 L("A slide with animation, transition or @keyframes gets a notice: in a talk the audience cannot turn the motion off. Nothing moves by itself for longer than 5 seconds, nothing flashes more than three times a second, and whatever moves is also readable without motion. Scrolling text (<marquee>) and <blink> are a violation. In the HTML export the app turns motion off when the system reports “Reduce motion”."),
                 L("Keep motion short and calm, or use static text."), ["2.2.2", "2.3.3"], steps: [.violation, .toCheck])),
        `internal`(themselves("flashing", .structure, L("Nothing flashes"),
               L("Nothing flashes more than three times per second, not even in videos or GIFs."),
               L("Remove rapid light-dark changes."), ["2.3.1"])),
        // Internal, not on the rules page (ADR 0038): motion (the Theme has no concept for it yet), app structure and diagrams (a limit of the presentation, not an accessibility issue: the table remains)
        `internal`(checked(.charts, .structure, L("Charts"),
                 L("The table behind a chart cannot be drawn and therefore stays visible as a table. Every cell needs a number; a donut cannot have negative values and at most six parts, and with more than 24 values labels can overlap."),
                 L("Give every cell a number, merge small parts and show fewer values if labels overlap."), [], steps: [.toCheck])),
`internal`(partially(.buildingBlocks, .structure, L("Use building blocks fittingly"),
                 L("Flow (flow-horizontal, flow-vertical), cycle (cycle) and pyramid (pyramid) are ordered lists <ol>, a hierarchy (hierarchy) contains nested lists. Whether the order really matters is up to you: <ol> for sequences, otherwise <ul>."),
                 L("Use <ol class=\"flow-horizontal\"> for steps, <ul class=\"group-horizontal\"> for groups without an order and a nested list for <ul class=\"hierarchy\">."), ["1.3.1"], steps: [.toCheck])),
        `internal`(checked(.slideType, .structure, L("Slide type"),
                 L("The slide type is a property of the slide. Its wrapper, the class in the HTML, is not in the HTML of the slide."),
                 L("Choose the slide type in the slide settings and remove the class from the HTML."), [], steps: [.toCheck])),
    ] }

    private static func `internal`(_ entry: Entry) -> Entry {
        var e = entry
        e.`internal` = true
        return e
    }
}

extension RuleID {
    public var info: RuleInfo { RuleCatalog.info(identifier: rawValue)! }
}
