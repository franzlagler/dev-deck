import DevDeckCore
import Foundation

/// Remembers the document of each slide for the sidebar thumbnails.
///
/// The sidebar rebuilds its rows on every click. Without a memo, the whole document (Theme, styling, syntax coloring)
/// would be created anew for every slide, even if nothing has changed. An entry is valid as long as
/// slide, number, slide count, language, Theme and media are the same: everything the document depends on.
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

    /// The slide's document with placeholder images (as when editing).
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
        // Deleted slides should not fill up memory.
        if eintraege.count > 500 { eintraege.removeAll() }
        eintraege[slide.id] = Eintrag(slide: slide, nummer: nummer, anzahl: deck.slides.count, sprache: deck.sprache,
                                      theme: deck.theme, medien: medien, html: html)
        schloss.unlock()
        return html
    }
}
