/// Identifier of a check rule of the rule set. It stays stable; the number users see is in the rule catalog (ADR 0034).
public enum RuleID: String, Sendable, CaseIterable {
    case slideTitle, headings, textAlternative, contrast, language, links, tables, motion
    case tablesNames = "tables-names"
    case tokenColors = "token-colors"
    case background, video, slideType
    case textOnImage = "text-on-image"
    case paragraphs, buildingBlocks, emptyElements = "empty-elements", readingOrder
    case emptyHeadings = "empty-headings"
    case charts
    case textAlternativeQuality = "text-alternative-quality"
}

/// A concrete violation of a rule by a slide or by the deck as a whole.
public struct Finding: Equatable, Sendable {
    /// How certain the finding is (ADR 0031).
    public enum Step: String, CaseIterable, Sendable {
        /// The violation is proven. A hard block for the agent, a warning before presenting and export.
        case violation
        /// The app cannot reliably judge compliance; the user checks it themselves. No block, no warning.
        case toCheck = "to_check"

        public var name: String { Localization.display(self == .violation ? "Violation" : "Notice") }

        /// SF Symbol – besides color the second distinguishing feature.
        public var symbol: String { self == .violation ? "xmark.octagon.fill" : "exclamationmark.triangle.fill" }
    }

    public let rule: RuleID
    /// The affected slide; `nil` if the finding concerns the deck as a whole.
    public let slideID: Slide.ID?
    public let message: String
    public let step: Step

    public init(rule: RuleID, slideID: Slide.ID?, message: String, step: Step = .violation) {
        self.rule = rule
        self.slideID = slideID
        self.message = message
        self.step = step
    }

    public var concernsDeck: Bool { slideID == nil }
}

/// A single rule of the rule set. It can check slides, the deck as a whole, or both.
public protocol Rule: Sendable {
    var id: RuleID { get }
    func check(_ slide: Slide) -> [Finding]
    func checkDeck(_ deck: Deck) -> [Finding]
    /// Level of this rule's findings when a message names none of its own (ADR 0040): Violation only for clearly measurable things.
    var standardStep: Finding.Step { get }
}

extension Rule {
    public func check(_ slide: Slide) -> [Finding] { [] }
    public func checkDeck(_ deck: Deck) -> [Finding] { [] }
    public var standardStep: Finding.Step { .violation }

    func finding(_ slide: Slide, _ message: String, step: Finding.Step? = nil) -> Finding {
        Finding(rule: id, slideID: slide.id, message: message, step: step ?? standardStep)
    }
}

/// The rules every slide is checked against – the same for manual and agent changes.
public struct Rules: Sendable {
    public let rules: [any Rule]

    public init(rules: [any Rule]) {
        self.rules = rules
    }

    public static let standard = Rules(rules: [
        SlideTitleRule(),
        HeadingsRule(),
        TextAlternativeRule(),
        LanguageRule(),
        LinkRule(),
        TablesRule(),
        TablesNamesRule(),
        MotionRule(),
        ContrastRule(),
        TokenColorsRule(),
        BackgroundRule(),
        VideoRule(),
        SlideTypeRule(),
        TextOnImageRule(),
        ParagraphsRule(),
        BuildingBlocksRule(),
        EmptyElementsRule(),
        EmptyHeadingsRule(),
        ChartsRule(),
        ReadingOrderRule(),
        TextAlternativeQualityRule(),
    ])

    public func check(_ slide: Slide) -> [Finding] {
        rules.flatMap { $0.check(slide) }
    }

    /// All findings of a deck: first those of the deck as a whole, then those of the slides.
    public func check(_ deck: Deck) -> [Finding] {
        rules.flatMap { $0.checkDeck(deck) } + deck.slides.flatMap(check)
    }
}

extension Sequence where Element == Finding {
    /// Proven violations.
    public var violations: [Finding] { filter { $0.step == .violation } }
    /// Findings the user has to check themselves.
    public var toCheck: [Finding] { filter { $0.step == .toCheck } }
}
