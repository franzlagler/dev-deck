import Foundation

/// What the agent may do in a deck (Einstellungen ▸ Agent): read only, edit, or also delete slides.
/// The levels build on each other; deleting is off by default.
public enum AgentPermissions: String, CaseIterable, Comparable, Sendable {
    case read, edit, delete

    public static func < (a: Self, b: Self) -> Bool { a.rank < b.rank }
    private var rank: Int { switch self { case .read: 0; case .edit: 1; case .delete: 2 } }

    /// Name in the app language.
    public var name: String {
        switch self {
        case .read: Localization.display("Nur lesen")
        case .edit: Localization.display("Lesen und bearbeiten")
        case .delete: Localization.display("Lesen, bearbeiten und Folien löschen")
        }
    }

    /// The level a tool requires; `nil` for an unknown tool.
    public static func needed(tool: String) -> AgentPermissions? {
        switch tool {
        case "context_read", "deck_overview", "slide_read", "media_list", "theme_read", "rules_read", "notes_read":
            .read
        case "slide_create", "slide_replace", "slide_write", "slides_arrange", "language_set", "background_set",
             "slide_type_set", "notes_write":
            .edit
        case "slide_delete":
            .delete
        default:
            nil
        }
    }

    /// The message to the agent when a level is missing: it should not keep trying but ask the user.
    func message(`for` tool: String, needed: AgentPermissions) -> String {
        switch needed {
        case .delete:
            "Das Löschen von Folien ist in den Einstellungen von Dev Deck nicht erlaubt. Versuche es nicht erneut; sage dem Nutzer, dass er das Löschen unter Einstellungen ▸ Agent erlauben muss."
        default:
            "Das Bearbeiten ist in den Einstellungen von Dev Deck nicht erlaubt: Der Agent darf nur lesen. Versuche es nicht erneut; sage dem Nutzer, dass er das Bearbeiten unter Einstellungen ▸ Agent erlauben muss."
        }
    }
}
