import DevDeckCore
import Observation

/// Was das Deck-Fenster über das HTML-Feld wissen muss, um Elemente an der richtigen Stelle einzufügen.
@MainActor
@Observable
final class EditorZustand {
    struct Anfrage: Equatable {
        let slideID: Slide.ID
        let cursor: Int
    }

    /// Zuletzt gesetzte Cursorposition (UTF-16) je Slide – nur aus echter Bedienung des Feldes.
    var cursor: [Slide.ID: Int] = [:]
    /// Nach dem Einfügen: Cursor dorthin setzen, Feld fokussieren und hinscrollen.
    var anfrage: Anfrage?
    /// Der Knopf „HTML einrücken“ wurde für diese Slide gedrückt; das Feld rückt den Text ein (ADR 0036).
    var einrueckenAnfrage: Slide.ID?
}
