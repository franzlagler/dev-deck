import Foundation

/// Where the agent setup stands – the status header in Einstellungen ▸ Agent (ADR 0059).
public enum AgentSetup {
    /// State of the helper program copy, as the app knows it.
    public enum Helper: Sendable { case missing, outdated, locked, ready }

    public enum Status: Equatable, Sendable {
        case helperToolMissing, locked, integrationRunsNot, readyToTheConnect, connected

        /// How many steps the setup has: with the lock, „Freigeben“ is added.
        public var steps: Int { self == .locked ? 3 : 2 }

        public var title: String {
            switch self {
            case .helperToolMissing: Localization.display("Noch nicht eingerichtet")
            case .locked: Localization.display("Noch ein Schritt nötig")
            case .integrationRunsNot: Localization.display("Die Verbindung startet nicht")
            case .readyToTheConnect: Localization.display("Bereit für Claude")
            case .connected: Localization.display("Claude ist verbunden")
            }
        }

        public var explanation: String {
            switch self {
            case .helperToolMissing: Localization.display("Installiere die Verbindung, damit Claude Dev Deck erreicht.")
            case .locked: Localization.display("macOS hält die Verbindung zurück.")
            case .integrationRunsNot: Localization.display("Schalte „Agent verwenden“ aus und wieder ein.")
            case .readyToTheConnect: Localization.display("Verbinde jetzt Claude Code oder Claude Desktop.")
            case .connected: Localization.display("Claude kann dein vorderstes Deck lesen und bearbeiten.")
            }
        }
    }

    public static func status(helper: Helper, integrationRuns: Bool, connected: Bool) -> Status {
        switch helper {
        case .missing, .outdated: .helperToolMissing
        case .locked: .locked
        case .ready:
            if !integrationRuns { .integrationRunsNot } else { connected ? .connected : .readyToTheConnect }
        }
    }
}

extension AgentPermissions {
    /// A short clause on what Claude can do with this level.
    public var explanation: String {
        switch self {
        case .read: Localization.display("Folien ansehen")
        case .edit: Localization.display("Folien ändern und anlegen")
        case .delete: Localization.display("Folien ändern, anlegen und löschen")
        }
    }
}
