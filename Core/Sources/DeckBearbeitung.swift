import Foundation

/// Structural changes to a deck. Each method is a domain operation;
/// the app makes each of them undoable as one step.
extension Deck {
    /// Creates a new slide with a Folientitel, directly after `bezug` or at the end.
    /// - Returns: the ID of the new slide.
    @discardableResult
    public mutating func neueSlide(nach bezug: Slide.ID?) -> Slide.ID {
        let id = freieSlideID()
        let slide = Slide(id: id, html: "<h2>Neue Slide</h2>")
        if let bezug, let index = slides.firstIndex(where: { $0.id == bezug }) {
            slides.insert(slide, at: index + 1)
        } else {
            slides.append(slide)
        }
        return id
    }

    public mutating func loescheSlide(_ id: Slide.ID) {
        slides.removeAll { $0.id == id }
    }

    /// Moves the slides at the positions `quellen` before the position `ziel`
    /// (same semantics as drag and drop in a list).
    public mutating func verschiebeSlides(von quellen: IndexSet, nach ziel: Int) {
        let bewegt = quellen.map { slides[$0] }
        let zielNachEntfernen = ziel - quellen.count { $0 < ziel }
        for index in quellen.reversed() {
            slides.remove(at: index)
        }
        slides.insert(contentsOf: bewegt, at: zielNachEntfernen)
    }

    /// Moves a slide by `schritte` positions; beyond the edge nothing happens.
    public mutating func rueckeSlide(_ id: Slide.ID, um schritte: Int) {
        guard let index = slides.firstIndex(where: { $0.id == id }) else { return }
        let ziel = index + schritte
        guard slides.indices.contains(ziel) else { return }
        slides.swapAt(index, ziel)
    }

    public mutating func setzeHTML(_ html: String, fuer id: Slide.ID) {
        guard let index = slides.firstIndex(where: { $0.id == id }) else { return }
        slides[index].html = html
    }

    private func freieSlideID() -> Slide.ID {
        let vergeben = Set(slides.map(\.id))
        var nummer = slides.count + 1
        while vergeben.contains("slide-\(nummer)") {
            nummer += 1
        }
        return "slide-\(nummer)"
    }
}
