import DevDeckCore
import Foundation

/// Merkt das Dokument jeder Folie für die Vorschaubilder der Seitenleiste.
///
/// Die Seitenleiste baut ihre Zeilen bei jedem Klick neu auf. Ohne Merkzettel entstünde dabei für jede Folie das ganze
/// Dokument (Theme, Gestaltung, Syntax-Färbung) von Neuem, auch wenn sich nichts geändert hat. Ein Eintrag gilt, solange
/// Folie, Nummer, Folienzahl, Sprache, Theme und Medien gleich sind: alles, wovon das Dokument abhängt.
final class FolienDokumentCache: @unchecked Sendable {
    static let geteilt = FolienDokumentCache()

    private struct Eintrag {
        let slide: Slide
        let nummer: Int
        let anzahl: Int
        let sprache: String
        let theme: Theme
        let medien: String
        let html: String
    }

    private var eintraege: [Slide.ID: Eintrag] = [:]
    private let schloss = NSLock()

    /// Das Dokument der Folie mit Platzhalterbildern (wie beim Bearbeiten).
    func html(fuer slide: Slide, nummer: Int, in deck: Deck) -> String {
        let medien = deck.medien.keys.sorted().map { "\($0):\(deck.medien[$0]?.kennwert ?? "")" }.joined(separator: "|")
        schloss.lock()
        if let e = eintraege[slide.id], e.slide == slide, e.nummer == nummer, e.anzahl == deck.slides.count,
           e.sprache == deck.sprache, e.theme == deck.theme, e.medien == medien {
            schloss.unlock()
            return e.html
        }
        schloss.unlock()
        let html = FolienGeruest.dokument(fuer: slide, in: deck, platzhalter: true)
        schloss.lock()
        // Gelöschte Folien sollen den Speicher nicht füllen.
        if eintraege.count > 500 { eintraege.removeAll() }
        eintraege[slide.id] = Eintrag(slide: slide, nummer: nummer, anzahl: deck.slides.count, sprache: deck.sprache,
                                      theme: deck.theme, medien: medien, html: html)
        schloss.unlock()
        return html
    }
}
