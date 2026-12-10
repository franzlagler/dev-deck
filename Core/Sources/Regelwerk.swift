/// Identifier of a check rule of the Regelwerk. It stays stable; the number users see is in the rule catalog (ADR 0034).
public enum RegelID: String, Sendable, CaseIterable {
    case folientitel, ueberschriften, textalternative, kontrast, sprache, links, tabellen, bewegung
    case tabellenNamen = "tabellen-namen"
    case tokenFarben = "token-farben"
    case hintergrund, video, folienart
    case textAufBild = "text-auf-bild"
    case absaetze, bausteine, leereElemente = "leere-elemente", lesereihenfolge
    case leereUeberschriften = "leere-ueberschriften"
    case diagramme
    case alternativtextQualitaet = "alternativtext-qualitaet"
}

/// A concrete violation of a rule by a slide or by the deck as a whole.
public struct Befund: Equatable, Sendable {
    /// How certain the Befund is (ADR 0031).
    public enum Stufe: String, CaseIterable, Sendable {
        /// The violation is proven. A hard block for the agent, a warning before presenting and export.
        case verstoss
        /// The app cannot reliably judge compliance; the user checks it themselves. No block, no warning.
        case zuPruefen = "zu_pruefen"

        public var name: String { Lokalisierung.anzeige(self == .verstoss ? "Verstoß" : "Hinweis") }

        /// SF Symbol – besides color the second distinguishing feature.
        public var symbol: String { self == .verstoss ? "xmark.octagon.fill" : "exclamationmark.triangle.fill" }
    }

    public let regel: RegelID
    /// The affected slide; `nil` if the Befund concerns the deck as a whole.
    public let slideID: Slide.ID?
    public let meldung: String
    public let stufe: Stufe

    public init(regel: RegelID, slideID: Slide.ID?, meldung: String, stufe: Stufe = .verstoss) {
        self.regel = regel
        self.slideID = slideID
        self.meldung = meldung
        self.stufe = stufe
    }

    public var betrifftDeck: Bool { slideID == nil }
}

/// A single rule of the Regelwerk. It can check slides, the deck as a whole, or both.
public protocol Regel: Sendable {
    var id: RegelID { get }
    func pruefe(_ slide: Slide) -> [Befund]
    func pruefeDeck(_ deck: Deck) -> [Befund]
    /// Level of this rule's Befunde when a message names none of its own (ADR 0040): Verstoß only for clearly measurable things.
    var standardStufe: Befund.Stufe { get }
}

extension Regel {
    public func pruefe(_ slide: Slide) -> [Befund] { [] }
    public func pruefeDeck(_ deck: Deck) -> [Befund] { [] }
    public var standardStufe: Befund.Stufe { .verstoss }

    func befund(_ slide: Slide, _ meldung: String, stufe: Befund.Stufe? = nil) -> Befund {
        Befund(regel: id, slideID: slide.id, meldung: meldung, stufe: stufe ?? standardStufe)
    }
}

/// The rules every slide is checked against – the same for manual and agent changes.
public struct Regelwerk: Sendable {
    public let regeln: [any Regel]

    public init(regeln: [any Regel]) {
        self.regeln = regeln
    }

    public static let standard = Regelwerk(regeln: [
        FolientitelRegel(),
        UeberschriftenRegel(),
        TextalternativeRegel(),
        SpracheRegel(),
        LinkRegel(),
        TabellenRegel(),
        TabellenNamenRegel(),
        BewegungRegel(),
        KontrastRegel(),
        TokenFarbenRegel(),
        HintergrundRegel(),
        VideoRegel(),
        FolienartRegel(),
        TextAufBildRegel(),
        AbsaetzeRegel(),
        BausteineRegel(),
        LeereElementeRegel(),
        LeereUeberschriftenRegel(),
        DiagrammeRegel(),
        LesereihenfolgeRegel(),
        AlternativtextQualitaetRegel(),
    ])

    public func pruefe(_ slide: Slide) -> [Befund] {
        regeln.flatMap { $0.pruefe(slide) }
    }

    /// All Befunde of a deck: first those of the deck as a whole, then those of the slides.
    public func pruefe(_ deck: Deck) -> [Befund] {
        regeln.flatMap { $0.pruefeDeck(deck) } + deck.slides.flatMap(pruefe)
    }
}

extension Sequence where Element == Befund {
    /// Proven violations.
    public var verstoesse: [Befund] { filter { $0.stufe == .verstoss } }
    /// Befunde the user has to check themselves.
    public var zuPruefen: [Befund] { filter { $0.stufe == .zuPruefen } }
}
