import DevDeckCore
import Observation

/// What the deck window needs to know about the HTML field to insert elements at the right place.
@MainActor
@Observable
final class EditorZustand {
    struct Anfrage: Equatable {
        let slideID: Slide.ID
        let cursor: Int
    }

    /// Most recently set cursor position (UTF-16) per slide – only from real use of the field.
    var cursor: [Slide.ID: Int] = [:]
    /// After insertion: set the cursor there, focus the field and scroll to it.
    var anfrage: Anfrage?
    /// The "HTML einrücken" button was pressed for this slide; the field indents the text (ADR 0036).
    var einrueckenAnfrage: Slide.ID?
}
