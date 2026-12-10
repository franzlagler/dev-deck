import Foundation

/// Structural changes to a deck. Each method is a domain operation;
/// the app makes each of them undoable as one step.
extension Deck {
    /// Creates a new slide with a Folientitel, directly after `bezug` or at the end.
    /// - Returns: the ID of the new slide.
    @discardableResult
    public mutating func newSlide(by reference: Slide.ID?) -> Slide.ID {
        let id = freeSlideID()
        let slide = Slide(id: id, html: "<h2>Neue Slide</h2>")
        if let reference, let index = slides.firstIndex(where: { $0.id == reference }) {
            slides.insert(slide, at: index + 1)
        } else {
            slides.append(slide)
        }
        return id
    }

    public mutating func deleteSlide(_ id: Slide.ID) {
        slides.removeAll { $0.id == id }
    }

    /// Moves the slides at the positions `quellen` before the position `ziel`
    /// (same semantics as drag and drop in a list).
    public mutating func moveSlides(of sources: IndexSet, by target: Int) {
        let moved = sources.map { slides[$0] }
        let targetByRemove = target - sources.count { $0 < target }
        for index in sources.reversed() {
            slides.remove(at: index)
        }
        slides.insert(contentsOf: moved, at: targetByRemove)
    }

    /// Moves a slide by `schritte` positions; beyond the edge nothing happens.
    public mutating func advanceSlide(_ id: Slide.ID, `for` steps: Int) {
        guard let index = slides.firstIndex(where: { $0.id == id }) else { return }
        let target = index + steps
        guard slides.indices.contains(target) else { return }
        slides.swapAt(index, target)
    }

    public mutating func setHTML(_ html: String, `for` id: Slide.ID) {
        guard let index = slides.firstIndex(where: { $0.id == id }) else { return }
        slides[index].html = html
    }

    private func freeSlideID() -> Slide.ID {
        let assigned = Set(slides.map(\.id))
        var number = slides.count + 1
        while assigned.contains("slide-\(number)") {
            number += 1
        }
        return "slide-\(number)"
    }
}
