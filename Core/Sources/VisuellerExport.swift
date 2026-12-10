import CoreGraphics
import Foundation

/// Visueller Export: ein PDF, ausdrücklich nicht barrierefrei, standardmäßig mit Textfassung (ADR 0008).
/// Hier steht, was ins PDF kommt und wie die Dateien heißen; das Zeichnen übernimmt die App mit WebKit.
public enum VisuellerExport {
    public struct Optionen: Equatable, Sendable {
        /// Eine Seite pro Schritt der Code-Hervorhebung statt einer pro Folie.
        public var seiteProSchritt = false
        /// Speaker Notes in PDF und Textfassung – beide immer gleich.
        public var mitNotizen = false
        public var mitTextfassung = true

        public init() {}
    }

    /// Eine PDF-Seite: Folie (ab 0) im Schritt der Code-Hervorhebung (`nil` = ohne Hervorhebung).
    public struct Seite: Equatable, Sendable {
        public let folie: Int
        public let schritt: Int?

        public init(folie: Int, schritt: Int?) {
            self.folie = folie
            self.schritt = schritt
        }
    }

    /// Seiten in Vortragsreihenfolge. Pro Schritt: erst ohne Hervorhebung, dann jeder Schritt – wie beim Präsentieren.
    public static func seiten(fuer deck: Deck, proSchritt: Bool) -> [Seite] {
        deck.slides.enumerated().flatMap { index, slide -> [Seite] in
            let anzahl = proSchritt ? CodeSchritte.schritte(in: slide).count : 0
            return [Seite(folie: index, schritt: nil)] + (0..<anzahl).map { Seite(folie: index, schritt: $0 + 1) }
        }
    }

    /// Format einer Seite mit Speaker Notes: A4 hochkant in Punkten.
    public static let notizenseite = CGSize(width: 595, height: 842)

    public static func titel(von deck: Deck) -> String {
        deck.slides.first?.folientitel ?? Decktexte(sprache: deck.sprache).praesentation
    }

    public struct Dateinamen: Equatable, Sendable {
        public let ordner: String
        public let pdf: String
        public let textfassung: String

        public init(titel: String, sprache: String = "de") {
            let texte = Decktexte(sprache: sprache)
            let basis = titel
                .replacingOccurrences(of: ":", with: " –")
                .replacingOccurrences(of: "/", with: "-")
                .normalisiert
            let name = basis.isEmpty ? texte.praesentation : basis
            ordner = "\(name) – PDF"
            pdf = "\(name).pdf"
            textfassung = "\(name) – \(texte.textfassung).html"
        }
    }
}
