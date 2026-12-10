import CoreGraphics
import Foundation

/// Visual export: a PDF, explicitly not accessible, by default with Textfassung (ADR 0008).
/// This defines what goes into the PDF and how the files are named; the drawing is done by the app with WebKit.
public enum VisuellerExport {
    public struct Optionen: Equatable, Sendable {
        /// One page per step of code highlighting instead of one per slide.
        public var seiteProSchritt = false
        /// Speaker notes in PDF and Textfassung – both always the same.
        public var mitNotizen = false
        public var mitTextfassung = true

        public init() {}
    }

    /// A PDF page: slide (from 0) at a step of code highlighting (`nil` = without highlighting).
    public struct Seite: Equatable, Sendable {
        public let folie: Int
        public let schritt: Int?

        public init(folie: Int, schritt: Int?) {
            self.folie = folie
            self.schritt = schritt
        }
    }

    /// Pages in talk order. Per step: first without highlighting, then each step – as when presenting.
    public static func seiten(fuer deck: Deck, proSchritt: Bool) -> [Seite] {
        deck.slides.enumerated().flatMap { index, slide -> [Seite] in
            let anzahl = proSchritt ? CodeSchritte.schritte(in: slide).count : 0
            return [Seite(folie: index, schritt: nil)] + (0..<anzahl).map { Seite(folie: index, schritt: $0 + 1) }
        }
    }

    /// Format of a page with speaker notes: A4 portrait in points.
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
