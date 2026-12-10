import Foundation

/// Merkt sich die Befunde jeder Folie, solange sich die Folie nicht ändert: Beim Tippen wird nur die geänderte Folie neu
/// geprüft statt des ganzen Decks. Die Regeln einer Folie hängen nur von der Folie selbst ab; die Regeln des Decks
/// (Theme, Reihenfolge, Sprache) laufen jedes Mal, sie sind billig.
public final class BefundeSpeicher: @unchecked Sendable {
    private let schloss = NSLock()
    private var proFolie: [String: (folie: Slide, befunde: [Befund])] = [:]
    private var letztes: (deck: Deck, befunde: [Befund])?

    public init() {}

    public func pruefe(_ deck: Deck, mit regelwerk: Regelwerk = .standard) -> [Befund] {
        schloss.lock()
        defer { schloss.unlock() }
        if let letztes, letztes.deck == deck { return letztes.befunde }
        var neu: [String: (folie: Slide, befunde: [Befund])] = [:]
        var folienBefunde: [Befund] = []
        for folie in deck.slides {
            let befunde: [Befund]
            if let alt = proFolie[folie.id], alt.folie == folie {
                befunde = alt.befunde
            } else {
                befunde = regelwerk.pruefe(folie)
            }
            neu[folie.id] = (folie, befunde)
            folienBefunde += befunde
        }
        proFolie = neu
        let ergebnis = regelwerk.regeln.flatMap { $0.pruefeDeck(deck) } + folienBefunde
        letztes = (deck, ergebnis)
        return ergebnis
    }
}
