import CoreGraphics
import Foundation

/// Visual export: a PDF, explicitly not accessible, by default with text version (ADR 0008).
/// This defines what goes into the PDF and how the files are named; the drawing is done by the app with WebKit.
public enum VisualExport {
    public struct Options: Equatable, Sendable {
        /// One page per step of code highlighting instead of one per slide.
        public var pagePerStep = false
        /// Speaker notes in PDF and text version – both always the same.
        public var withNotes = false
        public var withTextVersion = true

        public init() {}
    }

    /// A PDF page: slide (from 0) at a step of code highlighting (`nil` = without highlighting).
    public struct Page: Equatable, Sendable {
        public let slide: Int
        public let step: Int?

        public init(slide: Int, step: Int?) {
            self.slide = slide
            self.step = step
        }
    }

    /// Pages in talk order. Per step: first without highlighting, then each step – as when presenting.
    public static func pages(`for` deck: Deck, perStep: Bool) -> [Page] {
        deck.slides.enumerated().flatMap { index, slide -> [Page] in
            let count = perStep ? CodeSteps.steps(in: slide).count : 0
            return [Page(slide: index, step: nil)] + (0..<count).map { Page(slide: index, step: $0 + 1) }
        }
    }

    /// Format of a page with speaker notes: A4 portrait in points.
    public static let notesPage = CGSize(width: 595, height: 842)

    public static func title(of deck: Deck) -> String {
        deck.slides.first?.slideTitle ?? DeckTexts(language: deck.language).presentation
    }

    public struct FileNames: Equatable, Sendable {
        public let folder: String
        public let pdf: String
        public let textVersion: String

        public init(title: String, language: String = "de") {
            let texts = DeckTexts(language: language)
            let basis = title
                .replacingOccurrences(of: ":", with: " –")
                .replacingOccurrences(of: "/", with: "-")
                .normalized
            let name = basis.isEmpty ? texts.presentation : basis
            folder = "\(name) – PDF"
            pdf = "\(name).pdf"
            textVersion = "\(name) – \(texts.textVersion).html"
        }
    }
}
