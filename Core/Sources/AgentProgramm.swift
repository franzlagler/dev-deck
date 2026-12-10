import Foundation

/// A program through which Claude accesses Dev Deck (ADR 0059).
public enum AgentProgramm: String, CaseIterable, Codable, Sendable {
    case claudeCode, claudeDesktop

    /// Recognizes the program by the name it sends when the connection starts (`clientInfo.name`).
    public init?(clientName: String?) {
        guard let name = clientName?.lowercased() else { return nil }
        if name.contains("code") { self = .claudeCode }
        else if name.contains("claude") { self = .claudeDesktop }
        else { return nil }
    }

    public var name: String {
        switch self {
        case .claudeCode: "Claude Code"
        case .claudeDesktop: "Claude Desktop"
        }
    }
}

/// When which program last called tools.
public struct AgentProgrammStand: Equatable, Codable, Sendable {
    private var zuletzt: [String: Date] = [:]

    public init() {}

    public init(daten: Data) throws {
        self = try JSONDecoder().decode(Self.self, from: daten)
    }

    public var daten: Data { (try? JSONEncoder().encode(self)) ?? Data() }

    public func gesehen(_ programm: AgentProgramm) -> Date? { zuletzt[programm.rawValue] }

    public mutating func sah(_ programm: AgentProgramm, am datum: Date = Date()) {
        zuletzt[programm.rawValue] = datum
    }

    public var verbundeneProgramme: [AgentProgramm] { AgentProgramm.allCases.filter { gesehen($0) != nil } }
}
