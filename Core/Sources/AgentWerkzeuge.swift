import Foundation

/// Result of a tool call: goes back to the agent as `tool_result`.
public struct ToolResult: Equatable, Sendable {
    public let content: JSONValue
    public let isError: Bool
    /// Short line for the chat history, e.g. „Folie 3 geändert“; `nil` for read-only access.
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
/// - Every change must be free of Befunde and reference errors, otherwise it is rejected.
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
            default: return .error("unknown_tool", "Das Werkzeug „\(name)“ gibt es nicht.")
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
            "slideType": .text(slide.slideType.rawValue),
            "background": slide.background.map { $0.json(theme: deck.theme) } ?? .null,
            "findings": .list(findings.map(\.json)),
            "violations": .number(Double(findings.violations.count)),
            "to_check": .number(Double(findings.toCheck.count)),
            "referenceErrors": .list(ReferenceCheck.check(slide, in: deck).map(\.json)),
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
            return .error("not_read", "Lies die Slide mit slide_lesen, bevor du sie änderst.")
        }
        guard !alt.isEmpty else { throw InputError(message: "„alt“ darf nicht leer sein.") }

        let hits = slide.html.components(separatedBy: alt).count - 1
        if hits == 0 {
            return .error("writeConflict",
                           "Die Textstelle steht so nicht (mehr) in der Slide – sie wurde vermutlich gerade vom Nutzer geändert. Lies die Slide neu und versuche es erneut.",
                           logger: "Schreibkonflikt bei Folie \(index + 1), lese neu")
        }
        if hits > 1 {
            return .error("mehrdeutig",
                           "Die Textstelle kommt \(hits)-mal vor. Nimm mehr umgebenden Text in „alt“ auf, damit sie eindeutig ist.")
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
            return .error("not_read", "Lies die Slide mit slide_lesen, bevor du sie überschreibst.")
        }
        guard state == slide.html else {
            return .error("writeConflict",
                           "Die Slide wurde seit deinem letzten Lesen geändert, vermutlich vom Nutzer. Lies sie neu und baue seine Änderung ein.",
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
            throw InputError(message: "„slide_ids“ muss eine Liste von Slide-IDs sein.")
        }
        let present = deck.slides.map(\.id)
        guard ids.count == present.count, Set(ids) == Set(present) else {
            return .error("invalid_input",
                           "„slide_ids“ muss jede Slide des Decks genau einmal enthalten: \(present.joined(separator: ", ")).")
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
        return .ok(["geloescht": .text(id)], logger: "Folie \(index + 1)\(title) gelöscht")
    }

    private func setLanguage(_ e: JSONValue, _ deck: inout Deck) throws -> ToolResult {
        let language = try e.mandatoryText("language")
        guard LanguageRule.isValid(language) else {
            return .error("finding", "„\(language)“ ist keine gültige Sprachangabe. Verwende z. B. „de“, „en“ oder „de-AT“.")
        }
        deck.language = language
        return .ok(["language": .text(language)], logger: "Sprache auf „\(language)“ gesetzt")
    }

    private func setSlideType(_ e: JSONValue, _ deck: inout Deck) throws -> ToolResult {
        let id = try e.mandatoryText("slide_id")
        let value = try e.mandatoryText("slideType")
        guard let kind = SlideType(rawValue: value) else {
            throw InputError(message: "„folienart“ ist eine von: \(SlideType.allCases.map(\.rawValue).joined(separator: ", ")).")
        }
        guard let (index, _) = Self.find(id, in: deck) else { return Self.unknown(id) }
        deck.setSlideType(kind, for: id)
        return .ok(["slide_id": .text(id), "slideType": .text(kind.rawValue)],
                   logger: "Folienart von Folie \(index + 1) auf „\(kind.name)“ gesetzt")
    }

    private func setBackground(_ e: JSONValue, _ deck: inout Deck) throws -> ToolResult {
        let id = try e.mandatoryText("slide_id")
        let kind = try e.mandatoryText("kind")
        guard let (index, slide) = Self.find(id, in: deck) else { return Self.unknown(id) }
        let colors = (e["colors"]?.list ?? []).compactMap(\.text)
        func checkColors(_ count: Int) throws {
            guard colors.count == count, colors.allSatisfy(Background.isValid) else {
                throw InputError(message: "„farben“ braucht \(count == 1 ? "a Color" : "two Colors"): eigene als #rrggbb oder eine Theme-Farbe als var(--color-…).")
            }
        }
        let background: Background?
        switch kind {
        case "keiner": background = nil
        case "color":
            try checkColors(1)
            background = .color(colors[0])
        case "gradient":
            try checkColors(2)
            let value = try e.optionalText("direction") ?? Background.Direction.byBottom.rawValue
            guard let direction = Background.Direction(rawValue: value) else {
                throw InputError(message: "„richtung“ ist eine von: \(Background.Direction.allCases.map(\.rawValue).joined(separator: ", ")).")
            }
            background = .gradient(colors[0], colors[1], direction: direction)
        case "image":
            let medium = try e.mandatoryText("medium")
            let value = try e.optionalText("display") ?? Background.Display.fill.rawValue
            guard let display = Background.Display(rawValue: value) else {
                throw InputError(message: "„darstellung“ ist „cover“ (Füllen) oder „contain“ (Einpassen).")
            }
            guard deck.media[medium] != nil else {
                return .error("unknown_medium", "Ein Medium „\(medium)“ gibt es nicht. Hole dir die Namen mit medien_auflisten.")
            }
            background = .image(medium, display: display)
        default:
            throw InputError(message: "„art“ ist eine von: keiner, farbe, verlauf, bild.")
        }

        var new = deck
        new.setBackground(background, for: id)
        let changed = new.slides[index]
        let findings = rules.check(changed)
            + BackgroundRule().checkDeck(Deck(language: new.language, slides: [changed], theme: new.theme))
        let newFindings = findings.filter { $0.rule == .background && !rules.check(slide).contains($0) }
        guard newFindings.isEmpty else {
            return .error("finding", "Der Hintergrund wurde nicht gesetzt, weil die Slide damit Befunde hätte.",
                           extra: ["findings": .list(newFindings.map(\.json))])
        }
        deck = new
        var response: [String: JSONValue] = ["slide_id": .text(id),
                                           "background": background.map { $0.json(theme: deck.theme) } ?? .null]
        if let font = background?.fontColors(for: deck.theme) { response["fontColors"] = .text(font.rawValue) }
        return .ok(.object(response), logger: "Hintergrund von Folie \(index + 1) geändert")
    }

    // MARK: - Helpers

    /// Checks a changed slide; returns a rejection if it has Befunde or reference errors.
    private func check(_ id: Slide.ID, in deck: Deck, action: String) -> ToolResult? {
        guard let slide = deck.slides.first(where: { $0.id == id }) else { return nil }
        // Only proven violations block; what the app cannot judge reliably remains the user's responsibility.
        let findings = rules.check(slide).violations
        let references = ReferenceCheck.check(slide, in: deck)
        let steps = CodeSteps.error(in: slide)
        guard !findings.isEmpty || !references.isEmpty || !steps.isEmpty else { return nil }
        return .error("finding",
                       "Die Änderung wurde nicht übernommen, weil die Slide danach Befunde, Verweisfehler oder Schrittfehler hätte. Behebe sie und versuche es erneut.",
                       extra: ["findings": .list(findings.map(\.json)),
                               "referenceErrors": .list(references.map(\.json)),
                               "stepError": .list(steps.map { .text($0.message) })])
    }

    static func find(_ id: Slide.ID, in deck: Deck) -> (Int, Slide)? {
        deck.slides.firstIndex { $0.id == id }.map { ($0, deck.slides[$0]) }
    }

    static func unknown(_ id: String) -> ToolResult {
        .error("unknown_slide", "Eine Slide mit der ID „\(id)“ gibt es nicht. Hole dir die IDs mit deck_ueberblick.")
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
                    "slideTitle": slide.slideTitle.map { .text($0) } ?? .null,
                    "violations": .number(Double(findings.violations.filter { $0.slideID == slide.id }.count)),
                    "to_check": .number(Double(findings.toCheck.filter { $0.slideID == slide.id }.count)),
                    "referenceErrors": .number(Double(references.filter { $0.slideID == slide.id }.count)),
                ]
            }),
            "deck_findings": .list(findings.filter(\.concernsDeck).map(\.json)),
        ])
    }

    /// All rules with number, check type and WCAG criteria, plus the writing aids for the agent only (ADR 0033, 0034).
    static func rules() -> ToolResult {
        .ok([
            "checkRules": .list(RuleCatalog.all.map { info in
                [
                    "identifier": .text(info.identifier),
                    "group": .text(info.group.rawValue), "checkType": .text(info.checkType.rawValue),
                    "title": .text(info.title), "check": .text(info.check), "fix": .text(info.fix),
                    "steps": .list(info.steps.map { .text($0.rawValue) }),
                    "wcag": .list(info.criteria.map {
                        ["number": .text($0.number), "name": .text($0.name), "step": .text($0.step)]
                    }),
                ]
            }),
            "writingAids": .list(AgentWritingAids.all.map { ["title": .text($0.title), "text": .text($0.text)] }),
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
            "sizeClasses": .object(Dictionary(uniqueKeysWithValues: SizeStep.allCases.map {
                ($0.className, JSONValue.text(TypoScale.px(theme.size($0))))
            })),
            "design": .object(Dictionary(uniqueKeysWithValues: DesignSchema.options.map { ($0.name, JSONValue.text(theme.design($0.name))) })),
            "contrastPairs": .list(theme.contrastPairs.map { pair in
                let `is` = Color(css: theme.value(pair.foreground))
                    .flatMap { v in Color(css: theme.value(pair.background)).map { v.contrast(to: $0) } } ?? 0
                return [
                    "foreground": .text("--\(pair.foreground)"),
                    "background": .text("--\(pair.background)"),
                    "minimum": .number(pair.minimum),
                    "contrast": .number((`is` * 100).rounded() / 100),
                    "satisfies": .bool(`is` >= pair.minimum),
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
                "verwendet_in": .list(deck.usages(ofMedium: name).map { .text($0) }),
            ]
            switch Deck.kind(ofMedium: name) {
            case .video:
                let accessories = deck.accessories(ofVideo: name)
                entry["kind"] = "video"
                entry["stillImage"] = accessories.stillImage.map { .text(Deck.reference(onMedium: $0)) } ?? .null
                entry["subtitle"] = .list(accessories.subtitle.map { .text(Deck.reference(onMedium: $0)) })
            case .image, .subtitle:
                entry["kind"] = "image"
                entry["textAlternative"] = .text(deck.textAlternative(ofMedium: name).text)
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
            throw InputError(message: "Pflichtfeld „\(key)“ fehlt oder ist kein Text.")
        }
        return value
    }

    func optionalText(_ key: String) throws -> String? {
        switch self[key] {
        case nil, .null?: return nil
        case .text(let t)?: return t
        default: throw InputError(message: "„\(key)“ muss Text sein.")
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
                 "Liefert den aktuellen Arbeitskontext in Dev Deck: die vom Nutzer ausgewählte Slide samt HTML, die Folienliste, Sprache, Medien sowie alle Befunde und Verweisfehler. Rufe es zu Beginn jedes Auftrags auf und immer, wenn sich der Nutzer auf „diese Slide“ oder „hier“ bezieht."),
        tool("deck_overview",
                 "Liefert Sprache, alle Slides (ID, Nummer, Folientitel, Anzahl Befunde) und Deck-Befunde. Rufe es auf, wenn du den aktuellen Aufbau des Decks brauchst, etwa nach eigenen Änderungen."),
        tool("slide_read",
                 "Liest das HTML einer Slide samt Befunden und Verweisfehlern. Pflicht, bevor du eine Slide mit slide_ersetzen oder slide_schreiben änderst – und erneut nach einem Schreibkonflikt.",
                 ["slide_id": text("ID der Slide")], mandatory: ["slide_id"]),
        tool("slide_create",
                 "Legt eine neue Slide an. Das HTML ist ein Fragment (kein <html>/<body>) mit genau einer <h2> als Folientitel. Wird abgelehnt, wenn die Slide Befunde oder Verweisfehler hätte.",
                 ["html": text("HTML-Fragment der Slide"),
                  "by_slide_id": text("Slide, nach der die neue eingefügt wird; weglassen für das Ende")],
                 mandatory: ["html"]),
        tool("slide_replace",
                 "Ersetzt eine exakte, eindeutige Textstelle im HTML einer Slide. Bevorzugtes Werkzeug für Änderungen: Gleichzeitige Änderungen des Nutzers an anderen Stellen bleiben erhalten. Wird abgelehnt bei Befunden, Verweisfehlern oder wenn die Stelle nicht (mehr) eindeutig vorkommt.",
                 ["slide_id": text("ID der Slide"),
                  "alt": text("Exakter bisheriger Text, mit genug Umgebung, um eindeutig zu sein"),
                  "new": text("Ersatztext")],
                 mandatory: ["slide_id", "alt", "new"]),
        tool("slide_write",
                 "Überschreibt das gesamte HTML einer Slide. Nur für große Umbauten; nur erlaubt, wenn die Slide seit deinem letzten slide_lesen unverändert ist (sonst Schreibkonflikt).",
                 ["slide_id": text("ID der Slide"), "html": text("Vollständiges neues HTML-Fragment")],
                 mandatory: ["slide_id", "html"]),
        tool("slides_arrange",
                 "Legt die Reihenfolge aller Slides fest. Die Liste muss jede Slide-ID des Decks genau einmal enthalten.",
                 ["slide_ids": ["type": "array", "items": ["type": "string"],
                                "description": "Alle Slide-IDs in der neuen Reihenfolge"]],
                 mandatory: ["slide_ids"]),
        tool("slide_delete",
                 "Löscht eine Slide. Nur, wenn der Nutzer das Entfernen ausdrücklich verlangt oder es zum Auftrag gehört.",
                 ["slide_id": text("ID der Slide")], mandatory: ["slide_id"]),
        tool("language_set",
                 "Setzt die Sprache des Decks als BCP-47-Angabe, z. B. „de“, „en“ oder „de-AT“.",
                 ["language": text("Sprachangabe")], mandatory: ["language"]),
        tool("theme_read",
                 "Liefert das Theme des Decks: die Größenklassen (size-sm bis size-4xl) mit ihren Pixelwerten, die Gestaltungsoptionen, die Kontrastpaare und die Tokens mit ihren Werten (Theme-Farben für hintergrund_setzen). Gestalte Slides über Klassen, nicht über Tokens. Das Theme selbst kannst du nicht ändern."),
        tool("rules_read",
                 "Liefert alle Prüfregeln mit Nummer, Prüfung, Behebung, Stufe (verstoss oder zu_pruefen) und WCAG-Kriterien, dazu Schreibhilfen, die nur für dich gelten (Code, Farben, Bausteine, Eigenschaften der Folie). Nutze es, wenn du unsicher bist, wie eine Slide richtig aussieht, oder um einen Befund zu verstehen."),
        tool("background_set",
                 "Setzt den Hintergrund einer Slide – eine Eigenschaft außerhalb des HTML. Farben sind Theme-Farben (var(--color-…)) oder eigene (#rrggbb); die Schriftfarben wählt die App automatisch und lehnt ab, wenn keine an jeder Stelle genug Kontrast hat. Ein Bild auf jeder Folie, immer dekorativ; den Kontrast sichert die App. Schreibe nie ein <img class=\"background\"> oder eigene Hintergrundfarben ins HTML.",
                 ["slide_id": text("ID der Slide"),
                  "kind": ["type": "string", "enum": ["keiner", "color", "gradient", "image"],
                          "description": "keiner = wie im Theme"],
                  "colors": ["type": "array", "items": ["type": "string"],
                             "description": "Bei farbe eine, bei verlauf zwei Farben: Theme-Farbe als var(--color-…) (zieht mit dem Theme mit) oder eigene als #rrggbb"],
                  "direction": ["type": "string", "enum": ["to-bottom", "to-right", "to-bottom-right", "radial"],
                               "description": "Richtung des Verlaufs; Standard to-bottom"],
                  "medium": text("Bei bild: Name des Mediums aus medien_auflisten"),
                  "display": ["type": "string", "enum": ["cover", "contain"],
                                  "description": "Bei bild: cover füllt die Folie (Standard), contain passt das Bild ein"]],
                 mandatory: ["slide_id", "kind"]),
        tool("slide_type_set",
                 "Setzt die Folienart einer Slide – eine Eigenschaft außerhalb des HTML. Die App legt die passende Hülle um den Inhalt: titelfolie (<h2> mit Untertitel), section (Kapiteltrenner mit <p>Teil n</p> und <h2>), statement (Aussage oder Frage als <h2>, groß und mittig), agenda (<h2>Agenda</h2> mit einer gewöhnlichen <ol>, jeder Punkt mit optionaler Unterzeile als <p>), vollbild (ein Bild über die ganze Folie: <h2 class=\"visually-hidden\">, <figure> mit <img> und optional <figcaption>), standard (freie Folie: Das HTML gestaltet mit Klassen). Schreibe die Hülle nie selbst ins HTML.",
                 ["slide_id": text("ID der Slide"),
                  "slideType": ["type": "string", "enum": ["standard", "titleSlide", "agenda", "section", "statement", "fullscreen"],
                                "description": "Die neue Folienart"]],
                 mandatory: ["slide_id", "slideType"]),
        tool("notes_read",
                 "Liest die Speaker Notes einer Slide: Text nur für den Vortragenden, kein Folieninhalt.",
                 ["slide_id": text("ID der Slide")], mandatory: ["slide_id"]),
        tool("notes_write",
                 "Ersetzt die Speaker Notes einer Slide. Reiner Text mit einfachem Markdown (Absätze, Listen, **fett**). Nutze es, wenn der Nutzer Notizen, Sprechtext oder Hinweise für den Vortrag möchte.",
                 ["slide_id": text("ID der Slide"), "notes": text("Vollständiger neuer Notiztext")],
                 mandatory: ["slide_id", "notes"]),
        tool("media_list",
                 "Listet die Medien (Bilder) des Decks mit ihrem Verweis für src-Attribute, der vom Nutzer hinterlegten Textalternative, einem fertigen <img>-Tag zum Einfügen und den Slides, die sie verwenden. Übernimm die hinterlegte Textalternative, wenn sie zum Zusammenhang passt; ist sie leer, formuliere eine. Andere Bilder als diese gibt es nicht; du kannst keine hinzufügen oder entfernen."),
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
        if let font = fontColors(for: theme) { object["fontColors"] = .text(font.rawValue) }
        return .object(object)
    }
}
