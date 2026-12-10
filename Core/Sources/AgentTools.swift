import Foundation

/// Result of a tool call: goes back to the agent as `tool_result`.
public struct ToolResult: Equatable, Sendable {
    public let content: JSONValue
    public let isError: Bool
    /// Short line for the chat history, e.g. “Slide 3 changed”; `nil` for read-only access.
    public let logger: String?

    public init(content: JSONValue, isError: Bool, logger: String?) {
        self.content = content
        self.isError = isError
        self.logger = logger
    }

    public static func ok(_ content: JSONValue, logger: String? = nil) -> Self {
        Self(content: content, isError: false, logger: logger)
    }

    public static func error(_ kind: String, _ message: String, extra: [String: JSONValue] = [:],
                       logger: String? = nil) -> Self {
        var object = extra
        object["error"] = .text(kind)
        object["message"] = .text(message)
        return Self(content: .object(object), isError: true, logger: logger)
    }
}

/// The tools through which the agent reads and changes a deck (ADR 0002).
///
/// - Every change must be free of findings and reference errors, otherwise it is rejected.
/// - Write conflicts: the agent may only write a slide completely if it is unchanged since its
///   last read; text replacements must find the passage unambiguously.
public struct AgentTools: Sendable {
    /// State of each slide as the agent last read or wrote it itself.
    private var read: [Slide.ID: String] = [:]
    private let rules: Rules

    public init(rules: Rules = .standard) {
        self.rules = rules
    }

    /// - Parameter rechte: what the user has allowed the agent (Einstellungen ▸ Agent); by default everything is allowed.
    public mutating func runFrom(name: String, input: JSONValue, deck: inout Deck,
                                   selectedSlide: Slide.ID? = nil, permissions: AgentPermissions = .delete) -> ToolResult {
        if let necessary = AgentPermissions.needed(tool: name), permissions < necessary {
            return .error("not_allowed", permissions.message(for: name, needed: necessary))
        }
        do {
            switch name {
            case "context_read":
                let context = (try? JSONValue.read(AgentContext.message(for: deck, selectedSlide: selectedSlide))) ?? [:]
                if let id = selectedSlide, let slide = deck.slides.first(where: { $0.id == id }) {
                    read[id] = slide.html  // the selected slide counts as read
                }
                return .ok(context)
            case "deck_overview": return Self.overview(deck, rules: rules)
            case "slide_read": return try read(input, deck)
            case "slide_create": return try create(input, &deck)
            case "slide_replace": return try replace(input, &deck)
            case "slide_write": return try write(input, &deck)
            case "slides_arrange": return try arrange(input, &deck)
            case "slide_delete": return try delete(input, &deck)
            case "language_set": return try setLanguage(input, &deck)
            case "media_list": return Self.media(deck)
            case "theme_read": return Self.theme(deck)
            case "rules_read": return Self.rules()
            case "background_set": return try setBackground(input, &deck)
            case "slide_type_set": return try setSlideType(input, &deck)
            case "notes_read":
                let id = try input.mandatoryText("slide_id")
                guard let (index, slide) = Self.find(id, in: deck) else { return Self.unknown(id) }
                return .ok(["slide_id": .text(id), "number": .number(Double(index + 1)), "notes": .text(slide.notes)])
            case "notes_write":
                let id = try input.mandatoryText("slide_id")
                let notes = try input.mandatoryText("notes")
                guard let (index, _) = Self.find(id, in: deck) else { return Self.unknown(id) }
                deck.slides[index].notes = notes
                return .ok(["slide_id": .text(id)], logger: "Notizen zu Folie \(index + 1) geändert")
            default: return .error("unknown_tool", "The tool “\(name)” does not exist.")
            }
        } catch let error as InputError {
            return .error("invalid_input", error.message)
        } catch {
            return .error("internal", "\(error)")
        }
    }

    // MARK: - Tools

    private mutating func read(_ e: JSONValue, _ deck: Deck) throws -> ToolResult {
        let id = try e.mandatoryText("slide_id")
        guard let (index, slide) = Self.find(id, in: deck) else { return Self.unknown(id) }
        read[id] = slide.html
        let findings = rules.check(deck).filter { $0.slideID == id }
        return .ok([
            "slide_id": .text(id),
            "number": .number(Double(index + 1)),
            "html": .text(slide.html),
            "slide_type": .text(slide.slideType.rawValue),
            "background": slide.background.map { $0.json(theme: deck.theme) } ?? .null,
            "findings": .list(findings.map(\.json)),
            "violations": .number(Double(findings.violations.count)),
            "to_check": .number(Double(findings.toCheck.count)),
            "reference_errors": .list(ReferenceCheck.check(slide, in: deck).map(\.json)),
        ])
    }

    private mutating func create(_ e: JSONValue, _ deck: inout Deck) throws -> ToolResult {
        let html = try e.mandatoryText("html")
        let reference = try e.optionalText("by_slide_id")
        if let reference, Self.find(reference, in: deck) == nil { return Self.unknown(reference) }

        var new = deck
        let id = new.newSlide(by: reference)
        new.setHTML(html, for: id)
        if let rejected = check(id, in: new, action: "created") { return rejected }

        deck = new
        read[id] = html
        let number = deck.slides.firstIndex { $0.id == id }! + 1
        return .ok(["slide_id": .text(id), "number": .number(Double(number))], logger: "Folie \(number) angelegt")
    }

    private mutating func replace(_ e: JSONValue, _ deck: inout Deck) throws -> ToolResult {
        let id = try e.mandatoryText("slide_id")
        let alt = try e.mandatoryText("alt")
        let newText = try e.mandatoryText("new")
        guard let (index, slide) = Self.find(id, in: deck) else { return Self.unknown(id) }
        guard read[id] != nil else {
            return .error("not_read", "Read the slide with slide_read before you change it.")
        }
        guard !alt.isEmpty else { throw InputError(message: "“alt” must not be empty.") }

        let hits = slide.html.components(separatedBy: alt).count - 1
        if hits == 0 {
            return .error("write_conflict",
                           "The passage is no longer in the slide as written – the user probably just changed it. Read the slide again and retry.",
                           logger: "Schreibkonflikt bei Folie \(index + 1), lese neu")
        }
        if hits > 1 {
            return .error("ambiguous",
                           "The passage occurs \(hits) times. Include more surrounding text in “alt” so that it is unique.")
        }

        var new = deck
        new.setHTML(slide.html.replacingOccurrences(of: alt, with: newText), for: id)
        if let rejected = check(id, in: new, action: "geändert") { return rejected }

        deck = new
        read[id] = new.slides[index].html
        return .ok(["slide_id": .text(id), "html": .text(new.slides[index].html)],
                   logger: "Folie \(index + 1) geändert")
    }

    private mutating func write(_ e: JSONValue, _ deck: inout Deck) throws -> ToolResult {
        let id = try e.mandatoryText("slide_id")
        let html = try e.mandatoryText("html")
        guard let (index, slide) = Self.find(id, in: deck) else { return Self.unknown(id) }
        guard let state = read[id] else {
            return .error("not_read", "Read the slide with slide_read before you overwrite it.")
        }
        guard state == slide.html else {
            return .error("write_conflict",
                           "The slide has changed since you last read it, probably by the user. Read it again and incorporate their change.",
                           logger: "Schreibkonflikt bei Folie \(index + 1), lese neu")
        }

        var new = deck
        new.setHTML(html, for: id)
        if let rejected = check(id, in: new, action: "geändert") { return rejected }

        deck = new
        read[id] = html
        return .ok(["slide_id": .text(id)], logger: "Folie \(index + 1) geändert")
    }

    private func arrange(_ e: JSONValue, _ deck: inout Deck) throws -> ToolResult {
        guard let ids = e["slide_ids"]?.list?.compactMap(\.text) else {
            throw InputError(message: "“slide_ids” must be a list of slide IDs.")
        }
        let present = deck.slides.map(\.id)
        guard ids.count == present.count, Set(ids) == Set(present) else {
            return .error("invalid_input",
                           "“slide_ids” must contain every slide of the deck exactly once: \(present.joined(separator: ", ")).")
        }
        let byID = Dictionary(uniqueKeysWithValues: deck.slides.map { ($0.id, $0) })
        deck.slides = ids.map { byID[$0]! }
        return .ok(["order": .list(ids.map { .text($0) })], logger: "Folien umsortiert")
    }

    private mutating func delete(_ e: JSONValue, _ deck: inout Deck) throws -> ToolResult {
        let id = try e.mandatoryText("slide_id")
        guard let (index, slide) = Self.find(id, in: deck) else { return Self.unknown(id) }
        deck.deleteSlide(id)
        read[id] = nil
        let title = slide.slideTitle.map { " „\($0)“" } ?? ""
        return .ok(["deleted": .text(id)], logger: "Folie \(index + 1)\(title) gelöscht")
    }

    private func setLanguage(_ e: JSONValue, _ deck: inout Deck) throws -> ToolResult {
        let language = try e.mandatoryText("language")
        guard LanguageRule.isValid(language) else {
            return .error("finding", "“\(language)” is not a valid language tag. Use e.g. “de”, “en” or “de-AT”.")
        }
        deck.language = language
        return .ok(["language": .text(language)], logger: "Sprache auf „\(language)“ gesetzt")
    }

    private func setSlideType(_ e: JSONValue, _ deck: inout Deck) throws -> ToolResult {
        let id = try e.mandatoryText("slide_id")
        let value = try e.mandatoryText("slide_type")
        guard let kind = SlideType(rawValue: value) else {
            throw InputError(message: "“slide_type” is one of: \(SlideType.allCases.map(\.rawValue).joined(separator: ", ")).")
        }
        guard let (index, _) = Self.find(id, in: deck) else { return Self.unknown(id) }
        deck.setSlideType(kind, for: id)
        return .ok(["slide_id": .text(id), "slide_type": .text(kind.rawValue)],
                   logger: "Folienart von Folie \(index + 1) auf „\(kind.name)“ gesetzt")
    }

    private func setBackground(_ e: JSONValue, _ deck: inout Deck) throws -> ToolResult {
        let id = try e.mandatoryText("slide_id")
        let kind = try e.mandatoryText("kind")
        guard let (index, slide) = Self.find(id, in: deck) else { return Self.unknown(id) }
        let colors = (e["colors"]?.list ?? []).compactMap(\.text)
        func checkColors(_ count: Int) throws {
            guard colors.count == count, colors.allSatisfy(Background.isValid) else {
                throw InputError(message: "“colors” needs \(count == 1 ? "one color" : "two colors"): custom ones as #rrggbb or a theme color as var(--color-…).")
            }
        }
        let background: Background?
        switch kind {
        case "none": background = nil
        case "color":
            try checkColors(1)
            background = .color(colors[0])
        case "gradient":
            try checkColors(2)
            let value = try e.optionalText("direction") ?? Background.Direction.byBottom.rawValue
            guard let direction = Background.Direction(rawValue: value) else {
                throw InputError(message: "“direction” is one of: \(Background.Direction.allCases.map(\.rawValue).joined(separator: ", ")).")
            }
            background = .gradient(colors[0], colors[1], direction: direction)
        case "image":
            let medium = try e.mandatoryText("medium")
            let value = try e.optionalText("display") ?? Background.Display.fill.rawValue
            guard let display = Background.Display(rawValue: value) else {
                throw InputError(message: "“display” is “cover” (fill) or “contain” (fit).")
            }
            guard deck.media[medium] != nil else {
                return .error("unknown_medium", "There is no medium “\(medium)”. Get the names with media_list.")
            }
            background = .image(medium, display: display)
        default:
            throw InputError(message: "“kind” is one of: none, color, gradient, image.")
        }

        var new = deck
        new.setBackground(background, for: id)
        let changed = new.slides[index]
        let findings = rules.check(changed)
            + BackgroundRule().checkDeck(Deck(language: new.language, slides: [changed], theme: new.theme))
        let newFindings = findings.filter { $0.rule == .background && !rules.check(slide).contains($0) }
        guard newFindings.isEmpty else {
            return .error("finding", "The background was not set because the slide would then have findings.",
                           extra: ["findings": .list(newFindings.map(\.json))])
        }
        deck = new
        var response: [String: JSONValue] = ["slide_id": .text(id),
                                           "background": background.map { $0.json(theme: deck.theme) } ?? .null]
        if let font = background?.fontColors(for: deck.theme) { response["font_colors"] = .text(font.rawValue) }
        return .ok(.object(response), logger: "Hintergrund von Folie \(index + 1) geändert")
    }

    // MARK: - Helpers

    /// Checks a changed slide; returns a rejection if it has findings or reference errors.
    private func check(_ id: Slide.ID, in deck: Deck, action: String) -> ToolResult? {
        guard let slide = deck.slides.first(where: { $0.id == id }) else { return nil }
        // Only proven violations block; what the app cannot judge reliably remains the user's responsibility.
        let findings = rules.check(slide).violations
        let references = ReferenceCheck.check(slide, in: deck)
        let steps = CodeSteps.error(in: slide)
        guard !findings.isEmpty || !references.isEmpty || !steps.isEmpty else { return nil }
        return .error("finding",
                       "The change was not applied because the slide would then have findings, reference errors or step errors. Fix them and try again.",
                       extra: ["findings": .list(findings.map(\.json)),
                               "reference_errors": .list(references.map(\.json)),
                               "step_error": .list(steps.map { .text($0.message) })])
    }

    static func find(_ id: Slide.ID, in deck: Deck) -> (Int, Slide)? {
        deck.slides.firstIndex { $0.id == id }.map { ($0, deck.slides[$0]) }
    }

    static func unknown(_ id: String) -> ToolResult {
        .error("unknown_slide", "There is no slide with the ID “\(id)”. Get the IDs with deck_overview.")
    }

    static func overview(_ deck: Deck, rules: Rules) -> ToolResult {
        let findings = rules.check(deck)
        let references = ReferenceCheck.check(deck)
        return .ok([
            "language": .text(deck.language),
            "slides": .list(deck.slides.enumerated().map { index, slide in
                [
                    "slide_id": .text(slide.id),
                    "number": .number(Double(index + 1)),
                    "slide_title": slide.slideTitle.map { .text($0) } ?? .null,
                    "violations": .number(Double(findings.violations.filter { $0.slideID == slide.id }.count)),
                    "to_check": .number(Double(findings.toCheck.filter { $0.slideID == slide.id }.count)),
                    "reference_errors": .number(Double(references.filter { $0.slideID == slide.id }.count)),
                ]
            }),
            "deck_findings": .list(findings.filter(\.concernsDeck).map(\.json)),
        ])
    }

    /// All rules with number, check type and WCAG criteria, plus the writing aids for the agent only (ADR 0033, 0034).
    static func rules() -> ToolResult {
        .ok([
            "check_rules": .list(RuleCatalog.all.map { info in
                [
                    "identifier": .text(info.identifier),
                    "group": .text(info.group.rawValue), "check_type": .text(info.checkType.rawValue),
                    "title": .text(info.title), "check": .text(info.check), "fix": .text(info.fix),
                    "steps": .list(info.steps.map { .text($0.rawValue) }),
                    "wcag": .list(info.criteria.map {
                        ["number": .text($0.number), "name": .text($0.name), "step": .text($0.step)]
                    }),
                ]
            }),
            "writing_aids": .list(AgentWritingAids.all.map { ["title": .text($0.title), "text": .text($0.text)] }),
        ])
    }

    static func theme(_ deck: Deck) -> ToolResult {
        let theme = deck.theme
        return .ok([
            "name": .text(theme.name),
            "tokens": .list(TokenSchema.tokens.map { token in
                [
                    "name": .text("--\(token.name)"),
                    "value": .text(theme.value(token.name)),
                    "description": .text(token.description),
                ]
            }),
            // Slides are styled via classes (ADR 0019): size classes with their size in slide pixels.
            "size_classes": .object(Dictionary(uniqueKeysWithValues: SizeStep.allCases.map {
                ($0.className, JSONValue.text(TypoScale.px(theme.size($0))))
            })),
            "design": .object(Dictionary(uniqueKeysWithValues: DesignSchema.options.map { ($0.name, JSONValue.text(theme.design($0.name))) })),
            "contrast_pairs": .list(theme.contrastPairs.map { pair in
                let actual = RGBColor(css: theme.value(pair.foreground))
                    .flatMap { v in RGBColor(css: theme.value(pair.background)).map { v.contrast(to: $0) } } ?? 0
                return [
                    "foreground": .text("--\(pair.foreground)"),
                    "background": .text("--\(pair.background)"),
                    "minimum": .number(pair.minimum),
                    "contrast": .number((actual * 100).rounded() / 100),
                    "satisfies": .bool(actual >= pair.minimum),
                ]
            }),
        ])
    }

    /// Main media; the still image and subtitles of a video belong to it (ADR 0014).
    static func media(_ deck: Deck) -> ToolResult {
        .ok(["media": .list(deck.mainMedia.map { name in
            var entry: [String: JSONValue] = [
                "name": .text(name),
                "reference": .text(Deck.reference(onMedium: name)),
                "used_in": .list(deck.usages(ofMedium: name).map { .text($0) }),
            ]
            switch Deck.kind(ofMedium: name) {
            case .video:
                let accessories = deck.accessories(ofVideo: name)
                entry["kind"] = "video"
                entry["still_image"] = accessories.stillImage.map { .text(Deck.reference(onMedium: $0)) } ?? .null
                entry["subtitle"] = .list(accessories.subtitle.map { .text(Deck.reference(onMedium: $0)) })
            case .image, .subtitle:
                entry["kind"] = "image"
                entry["text_alternative"] = .text(deck.textAlternative(ofMedium: name).text)
                entry["decorative"] = .bool(deck.textAlternative(ofMedium: name).decorative)
                entry["img"] = .text(deck.imageHTML(forMedium: name))
            }
            return .object(entry)
        })])
    }
}

struct InputError: Error {
    let message: String
}

private extension JSONValue {
    func mandatoryText(_ key: String) throws -> String {
        guard let value = self[key]?.text else {
            throw InputError(message: "Required field “\(key)” is missing or not text.")
        }
        return value
    }

    func optionalText(_ key: String) throws -> String? {
        switch self[key] {
        case nil, .null?: return nil
        case .text(let t)?: return t
        default: throw InputError(message: "“\(key)” must be text.")
        }
    }
}

extension Finding {
    var json: JSONValue {
        ["rule": .text(rule.rawValue), "step": .text(step.rawValue),
         "slide_id": slideID.map { .text($0) } ?? .null, "message": .text(message)]
    }
}

extension ReferenceErrors {
    var json: JSONValue {
        ["slide_id": .text(slideID), "reference": .text(reference), "message": .text(message)]
    }
}

// MARK: - Definitions for the API

extension AgentTools {
    private static func tool(_ name: String, _ description: String,
                                 _ properties: [String: JSONValue] = [:], mandatory: [String] = []) -> JSONValue {
        [
            "name": .text(name),
            "description": .text(description),
            "eager_input_streaming": true,
            "input_schema": [
                "type": "object",
                "properties": .object(properties),
                "required": .list(mandatory.map { .text($0) }),
                "additionalProperties": false,
            ],
        ]
    }

    private static func text(_ description: String) -> JSONValue {
        ["type": "string", "description": .text(description)]
    }

    public static let definitions: [JSONValue] = [
        tool("context_read",
                 "Returns the current working context in Dev Deck: the slide selected by the user including its HTML, the slide list, language, media and all findings and reference errors. Call it at the start of every task and whenever the user refers to “this slide” or “here”."),
        tool("deck_overview",
                 "Returns the language, all slides (ID, number, slide title, number of findings) and deck findings. Call it when you need the current structure of the deck, for example after your own changes."),
        tool("slide_read",
                 "Reads the HTML of a slide including findings and reference errors. Mandatory before you change a slide with slide_replace or slide_write – and again after a write conflict.",
                 ["slide_id": text("ID of the slide")], mandatory: ["slide_id"]),
        tool("slide_create",
                 "Creates a new slide. The HTML is a fragment (no <html>/<body>) with exactly one <h2> as the slide title. Rejected if the slide would have findings or reference errors.",
                 ["html": text("HTML fragment of the slide"),
                  "by_slide_id": text("Slide after which the new one is inserted; omit for the end")],
                 mandatory: ["html"]),
        tool("slide_replace",
                 "Replaces an exact, unambiguous passage in the HTML of a slide. Preferred tool for changes: concurrent changes by the user in other places are preserved. Rejected on findings, reference errors, or if the passage is not (or no longer) unique.",
                 ["slide_id": text("ID of the slide"),
                  "alt": text("Exact existing text, with enough surrounding context to be unique"),
                  "new": text("Replacement text")],
                 mandatory: ["slide_id", "alt", "new"]),
        tool("slide_write",
                 "Overwrites the entire HTML of a slide. Only for large rebuilds; only allowed if the slide is unchanged since your last slide_read (otherwise write conflict).",
                 ["slide_id": text("ID of the slide"), "html": text("Complete new HTML fragment")],
                 mandatory: ["slide_id", "html"]),
        tool("slides_arrange",
                 "Sets the order of all slides. The list must contain every slide ID of the deck exactly once.",
                 ["slide_ids": ["type": "array", "items": ["type": "string"],
                                "description": "All slide IDs in the new order"]],
                 mandatory: ["slide_ids"]),
        tool("slide_delete",
                 "Deletes a slide. Only if the user explicitly asks for removal or it is part of the task.",
                 ["slide_id": text("ID of the slide")], mandatory: ["slide_id"]),
        tool("language_set",
                 "Sets the language of the deck as a BCP-47 tag, e.g. “de”, “en” or “de-AT”.",
                 ["language": text("Language tag")], mandatory: ["language"]),
        tool("theme_read",
                 "Returns the theme of the deck: the size classes (size-sm to size-4xl) with their pixel values, the design options, the contrast pairs and the tokens with their values (theme colors for background_set). Style slides through classes, not tokens. You cannot change the theme itself."),
        tool("rules_read",
                 "Returns all check rules with number, check, fix, level (violation or to_check) and WCAG criteria, plus writing aids that apply only to you (code, colors, building blocks, slide properties). Use it when you are unsure how a slide should look or to understand a finding."),
        tool("background_set",
                 "Sets the background of a slide – a property outside the HTML. Colors are theme colors (var(--color-…)) or custom ones (#rrggbb); the app chooses the font colors automatically and rejects the change if none has enough contrast everywhere. An image works on every slide, always decorative; the app secures the contrast. Never write an <img class=\"background\"> or your own background colors into the HTML.",
                 ["slide_id": text("ID of the slide"),
                  "kind": ["type": "string", "enum": ["none", "color", "gradient", "image"],
                          "description": "none = as in the theme"],
                  "colors": ["type": "array", "items": ["type": "string"],
                             "description": "For color one, for gradient two colors: theme color as var(--color-…) (follows the theme) or custom as #rrggbb"],
                  "direction": ["type": "string", "enum": ["to-bottom", "to-right", "to-bottom-right", "radial"],
                               "description": "Direction of the gradient; default to-bottom"],
                  "medium": text("For image: name of the medium from media_list"),
                  "display": ["type": "string", "enum": ["cover", "contain"],
                                  "description": "For image: cover fills the slide (default), contain fits the image in"]],
                 mandatory: ["slide_id", "kind"]),
        tool("slide_type_set",
                 "Sets the slide type of a slide – a property outside the HTML. The app puts the matching shell around the content: titleSlide (<h2> with subtitle), section (chapter divider with <p>Part n</p> and <h2>), statement (claim or question as <h2>, large and centered), agenda (<h2>Agenda</h2> with an ordinary <ol>, each item with an optional sub line as <p>), fullscreen (an image across the whole slide: <h2 class=\"visually-hidden\">, <figure> with <img> and optionally <figcaption>), standard (free slide: the HTML is styled with classes). Never write the shell into the HTML yourself.",
                 ["slide_id": text("ID of the slide"),
                  "slide_type": ["type": "string", "enum": ["standard", "titleSlide", "agenda", "section", "statement", "fullscreen"],
                                "description": "The new slide type"]],
                 mandatory: ["slide_id", "slide_type"]),
        tool("notes_read",
                 "Reads the speaker notes of a slide: text only for the presenter, not slide content.",
                 ["slide_id": text("ID of the slide")], mandatory: ["slide_id"]),
        tool("notes_write",
                 "Replaces the speaker notes of a slide. Plain text with simple Markdown (paragraphs, lists, **bold**). Use it when the user wants notes, speaking text or hints for the talk.",
                 ["slide_id": text("ID of the slide"), "notes": text("Complete new note text")],
                 mandatory: ["slide_id", "notes"]),
        tool("media_list",
                 "Lists the media (images) of the deck with their reference for src attributes, the text alternative stored by the user, a ready-made <img> tag to insert and the slides that use them. Adopt the stored text alternative if it fits the context; if it is empty, write one. There are no other images than these; you cannot add or remove any."),
    ]
}

extension Background {
    /// The background for the agent, including the font colors the app chose for it.
    func json(theme: Theme) -> JSONValue {
        var object: [String: JSONValue] = ["kind": .text(kind.rawValue)]
        switch kind {
        case .color: object["colors"] = .list(colors.map { .text($0) })
        case .gradient:
            object["colors"] = .list(colors.map { .text($0) })
            object["direction"] = .text(direction.rawValue)
        case .image:
            object["medium"] = medium.map { .text($0) } ?? .null
            object["display"] = .text(display.rawValue)
        }
        if let font = fontColors(for: theme) { object["font_colors"] = .text(font.rawValue) }
        return .object(object)
    }
}
