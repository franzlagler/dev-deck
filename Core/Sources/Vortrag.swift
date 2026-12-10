import Foundation

/// The course of a talk: current slide and step of code highlighting.
/// „Weiter“ first runs through the steps of a slide, then the next slide;
/// „Zurück“ shows the previous slide at its last step.
public struct Talk: Equatable, Sendable {
    public private(set) var deck: Deck
    /// Index of the current slide (from 0).
    public private(set) var slide = 0
    /// Step of code highlighting (0 = no highlighting).
    public private(set) var step = 0

    public init(deck: Deck) { self.deck = deck }

    /// Takes over changes to the deck during the talk and keeps the position valid.
    public mutating func update(_ new: Deck) {
        deck = new
        slide = min(slide, max(0, deck.slides.count - 1))
        step = min(step, countSteps(slide))
    }

    public var currentSlide: Slide? { deck.slides.indices.contains(slide) ? deck.slides[slide] : nil }

    /// Index of the next slide; `nil` on the last one.
    public var nextSlide: Int? { slide + 1 < deck.slides.count ? slide + 1 : nil }

    public func countSteps(_ index: Int) -> Int {
        deck.slides.indices.contains(index) ? CodeSteps.steps(in: deck.slides[index]).count : 0
    }

    public mutating func next() {
        guard !deck.slides.isEmpty else { return }
        if step < countSteps(slide) { step += 1 }
        else if slide + 1 < deck.slides.count { slide += 1; step = 0 }
    }

    public mutating func back() {
        guard !deck.slides.isEmpty else { return }
        if step > 0 { step -= 1 }
        else if slide > 0 { slide -= 1; step = countSteps(slide) }
    }

    public mutating func first() { slide = 0; step = 0 }

    public mutating func last() { slide = max(0, deck.slides.count - 1); step = 0 }

    /// Jumps to slide number `nummer` (from 1); invalid numbers change nothing.
    public mutating func jump(toSlide number: Int) {
        guard (1...max(1, deck.slides.count)).contains(number), !deck.slides.isEmpty else { return }
        slide = number - 1
        step = 0
    }

    /// Announcement for VoiceOver on change.
    public var announcement: String {
        // Announcement by the app for the presenter: in the app language.
        guard let current = currentSlide else { return L("Keine Folien") }
        if step > 0 {
            let steps = CodeSteps.steps(in: current)
            let lines = CodeSteps.description(steps[step - 1].lines, language: Localization.language)
            return L("Schritt \(String(step)) von \(String(steps.count)): \(lines)")
        }
        let title = current.slideTitle.map { ": \($0)" } ?? ""
        return L("Folie \(String(slide + 1)) von \(String(deck.slides.count))") + title
    }

    /// Violations, reference errors and step errors – for the warning before the start. „Hinweis“ does not warn (ADR 0031).
    public static func openProblems(in deck: Deck) -> Int {
        openProblems(in: deck, findings: Rules.standard.check(deck))
    }

    /// Like `offeneProbleme(in:)`, with already computed Befunde of the deck (e.g. from the `BefundeSpeicher`):
    /// The check of the whole slides then does not run again.
    public static func openProblems(in deck: Deck, findings: [Finding]) -> Int {
        findings.violations.count
            + ReferenceCheck.check(deck).count
            + deck.slides.reduce(0) { $0 + CodeSteps.error(in: $1).count }
    }

    /// Befunde the user has to check themselves.
    public static func toCheck(in deck: Deck) -> Int {
        toCheck(findings: Rules.standard.check(deck))
    }

    public static func toCheck(findings: [Finding]) -> Int {
        findings.toCheck.count
    }
}
