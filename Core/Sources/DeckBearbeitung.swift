import Foundation

/// Strukturelle Änderungen an einem Deck. Jede Methode ist eine fachliche Operation;
/// die App macht jede davon als einen Schritt rückgängig.
extension Deck {
    /// Legt eine neue Slide mit Folientitel an, direkt nach `bezug` oder am Ende.
    /// - Returns: die ID der neuen Slide.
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

    /// Verschiebt die Slides an den Positionen `quellen` vor die Position `ziel`
    /// (gleiche Semantik wie Drag & Drop in einer Liste).
    public mutating func verschiebeSlides(von quellen: IndexSet, nach ziel: Int) {
        let bewegt = quellen.map { slides[$0] }
        let zielNachEntfernen = ziel - quellen.count { $0 < ziel }
        for index in quellen.reversed() {
            slides.remove(at: index)
        }
        slides.insert(contentsOf: bewegt, at: zielNachEntfernen)
    }

    /// Rückt eine Slide um `schritte` Positionen; über den Rand hinaus passiert nichts.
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
