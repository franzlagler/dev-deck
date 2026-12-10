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
            case .helperToolMissing: Localization.display("Not set up yet")
            case .locked: Localization.display("One more step needed")
            case .integrationRunsNot: Localization.display("The connection does not start")
            case .readyToTheConnect: Localization.display("Ready for Claude")
            case .connected: Localization.display("Claude is connected")
            }
        }

        public var explanation: String {
            switch self {
            case .helperToolMissing: Localization.display("Install the connection so Claude can reach Dev Deck.")
            case .locked: Localization.display("macOS is holding the connection back.")
            case .integrationRunsNot: Localization.display("Turn “Use agent” off and on again.")
            case .readyToTheConnect: Localization.display("Now connect Claude Code or Claude Desktop.")
            case .connected: Localization.display("Claude can read and edit your frontmost deck.")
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
        case .read: Localization.display("View slides")
        case .edit: Localization.display("Change and create slides")
        case .delete: Localization.display("Change, create and delete slides")
        }
    }
}
