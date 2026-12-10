import DevDeckCore
import Foundation
import Observation
import OSLog

private let logger = Logger(subsystem: "com.example.devdeck", category: "MCP")

/// An open deck window that the agent can access.
@MainActor
final class DeckWindow {
    let id = UUID()
    var read: () -> Deck
    var write: (Deck) -> Void
    var selection: () -> Slide.ID?
    /// What the agent last read in this deck (basis for write conflicts).
    var tools = AgentTools()
    /// Reports every tool call to the window: description and whether the deck was changed.
    var activity: (_ text: String, _ changed: Bool) -> Void = { _, _ in }

    init(read: @escaping () -> Deck, write: @escaping (Deck) -> Void, selection: @escaping () -> Slide.ID?) {
        self.read = read
        self.write = write
        self.selection = selection
    }
}

/// Accepts tool calls from `devdeck-mcp` and executes them on the active deck.
/// Runs only if agent access is allowed in the settings.
@MainActor
@Observable
final class MCPIntegration {
    static let shared = MCPIntegration()

    @ObservationIgnored private var window: [UUID: DeckWindow] = [:]
    /// Most recently active deck window – the active deck for the agent.
    @ObservationIgnored private var activeWindow: UUID?
    @ObservationIgnored private var server: SocketServer?
    /// Port of the running connection; `nil` when off.
    private(set) var port: UInt16?

    func start() {
        guard server == nil else { return }
        let home = Self.homeDirectory()
        let folder = "\(home)/\(ConnectionLog.folderName)"
        do {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
            let secret = ConnectionData.newSecret()
            let newServer = try SocketServer(secret: secret) { line in
                await MCPIntegration.edit(line)
            }
            try ConnectionData(port: newServer.port, secret: secret)
                .write(by: ConnectionLog.connectionFile(home: home))
            server = newServer
            port = newServer.port
            logger.notice("MCP integration listening on 127.0.0.1:\(newServer.port)")
        } catch {
            logger.error("MCP integration could not start: \(String(describing: error), privacy: .public)")
        }
    }

    /// Ends the connection and deletes the connection data – without permission no agent gets through.
    func stop() {
        server?.end()
        server = nil
        port = nil
        try? FileManager.default.removeItem(atPath: ConnectionLog.connectionFile(home: Self.homeDirectory()))
        logger.notice("MCP integration stopped")
    }

    func report(_ deck: DeckWindow) {
        window[deck.id] = deck
        if activeWindow == nil { activeWindow = deck.id }
    }

    func remove(_ id: UUID) {
        window[id] = nil
        if activeWindow == id { activeWindow = window.keys.first }
    }

    func activate(_ id: UUID) {
        if window[id] != nil { activeWindow = id }
    }

    private static func edit(_ line: String) async -> String {
        guard let (tool, input, client) = try? ConnectionLog.readRequest(line) else {
            return ConnectionLog.response(.error("invalid_request", "Anfrage nicht lesbar."))
        }
        return await MainActor.run {
            ConnectionLog.response(shared.runFrom(tool, input, client: client))
        }
    }

    private func runFrom(_ tool: String, _ input: JSONValue, client: String?) -> ToolResult {
        Setting.rememberProgram(AgentProgram(clientName: client))
        guard let id = activeWindow, let deck = window[id] else {
            return .error("no_deck", "In Dev Deck ist kein Deck geöffnet. Bitte den Nutzer, ein Deck zu öffnen oder anzulegen.")
        }
        var copy = deck.read()
        let result = deck.tools.runFrom(name: tool, input: input, deck: &copy,
                                                selectedSlide: deck.selection(), permissions: Setting.agentPermissionLevel)
        let changed = copy != deck.read()
        if changed { deck.write(copy) }
        deck.activity(result.logger ?? "liest das Deck", changed)
        if let line = result.logger {
            logger.notice("Agent: \(line, privacy: .public)")
        }
        return result
    }

    /// Real user directory; in the sandbox `NSHomeDirectory()` returns the container.
    static func homeDirectory() -> String {
        if let entry = getpwuid(getuid()), let path = entry.pointee.pw_dir {
            return String(cString: path)
        }
        return NSHomeDirectory()
    }
}
