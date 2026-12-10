import DevDeckCore
import Foundation

/// Remembers the document of each slide for the sidebar thumbnails.
///
/// The sidebar rebuilds its rows on every click. Without a memo, the whole document (Theme, styling, syntax coloring)
/// would be created anew for every slide, even if nothing has changed. An entry is valid as long as
/// slide, number, slide count, language, Theme and media are the same: everything the document depends on.
final class SlidesDocumentCache: @unchecked Sendable {
    static let shared = SlidesDocumentCache()

    private struct Entry {
        let slide: Slide
        let number: Int
        let count: Int
        let language: String
        let theme: Theme
        let media: String
        let html: String
    }

    private var entries: [Slide.ID: Entry] = [:]
    private let lock = NSLock()

    /// The slide's document with placeholder images (as when editing).
    func html(`for` slide: Slide, number: Int, in deck: Deck) -> String {
        let media = deck.media.keys.sorted().map { "\($0):\(deck.media[$0]?.metric ?? "")" }.joined(separator: "|")
        lock.lock()
        if let e = entries[slide.id], e.slide == slide, e.number == number, e.count == deck.slides.count,
           e.language == deck.language, e.theme == deck.theme, e.media == media {
            lock.unlock()
            return e.html
        }
        lock.unlock()
        let html = SlidesScaffold.document(for: slide, in: deck, placeholder: true)
        lock.lock()
        // Deleted slides should not fill up memory.
        if entries.count > 500 { entries.removeAll() }
        entries[slide.id] = Entry(slide: slide, number: number, count: deck.slides.count, language: deck.language,
                                      theme: deck.theme, media: media, html: html)
        lock.unlock()
        return html
    }
}
