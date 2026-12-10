import Foundation

/// A program through which Claude accesses Dev Deck (ADR 0059).
public enum AgentProgram: String, CaseIterable, Codable, Sendable {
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
public struct AgentProgramState: Equatable, Codable, Sendable {
    private var last: [String: Date] = [:]

    public init() {}

    public init(data: Data) throws {
        self = try JSONDecoder().decode(Self.self, from: data)
    }

    public var data: Data { (try? JSONEncoder().encode(self)) ?? Data() }

    public func seen(_ program: AgentProgram) -> Date? { last[program.rawValue] }

    public mutating func saw(_ program: AgentProgram, at date: Date = Date()) {
        last[program.rawValue] = date
    }

    public var connectedPrograms: [AgentProgram] { AgentProgram.allCases.filter { seen($0) != nil } }
}
