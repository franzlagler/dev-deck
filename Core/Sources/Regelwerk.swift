/// Kennung einer Prüfregel des Regelwerks. Sie bleibt stabil; die Nummer, die Nutzer sehen, steht im Regelkatalog (ADR 0034).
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

/// Ein konkreter Verstoß einer Slide oder des Decks als Ganzes gegen eine Regel.
public struct Befund: Equatable, Sendable {
    /// Wie sicher der Befund ist (ADR 0031).
    public enum Stufe: String, CaseIterable, Sendable {
        /// Der Verstoß ist nachgewiesen. Für den Agent eine harte Sperre, vor Präsentieren und Export eine Warnung.
        case verstoss
        /// Die App kann die Einhaltung nicht sicher beurteilen; der Nutzer prüft selbst. Keine Sperre, keine Warnung.
        case zuPruefen = "zu_pruefen"

        public var name: String { Lokalisierung.anzeige(self == .verstoss ? "Verstoß" : "Hinweis") }

        /// SF Symbol – neben der Farbe das zweite Unterscheidungsmerkmal.
        public var symbol: String { self == .verstoss ? "xmark.octagon.fill" : "exclamationmark.triangle.fill" }
    }

    public let regel: RegelID
    /// Die betroffene Slide; `nil`, wenn der Befund das Deck als Ganzes betrifft.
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

/// Eine einzelne Regel des Regelwerks. Sie kann Slides, das Deck als Ganzes oder beides prüfen.
public protocol Regel: Sendable {
    var id: RegelID { get }
    func pruefe(_ slide: Slide) -> [Befund]
    func pruefeDeck(_ deck: Deck) -> [Befund]
    /// Stufe der Befunde dieser Regel, wenn eine Meldung keine eigene nennt (ADR 0040): Verstoß nur bei eindeutig Messbarem.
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

/// Die Regeln, gegen die jede Slide geprüft wird – gleich für manuelle und Agent-Änderungen.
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

    /// Alle Befunde eines Decks: zuerst die des Decks als Ganzes, dann die der Slides.
    public func pruefe(_ deck: Deck) -> [Befund] {
        regeln.flatMap { $0.pruefeDeck(deck) } + deck.slides.flatMap(pruefe)
    }
}

extension Sequence where Element == Befund {
    /// Nachgewiesene Verstöße.
    public var verstoesse: [Befund] { filter { $0.stufe == .verstoss } }
    /// Befunde, die der Nutzer selbst prüfen muss.
    public var zuPruefen: [Befund] { filter { $0.stufe == .zuPruefen } }
}
