// devdeck-mcp – MCP server for Claude Desktop and Claude Code (ADR 0005).
//
// Speaks MCP over stdio (one JSON-RPC message per line) and forwards every tool call
// over the local connection (127.0.0.1, port and secret from ~/.devdeck/verbindung.json)
// to the running Dev Deck app. stdout belongs exclusively
// to the protocol; messages go to stderr.

import DevDeckCore
import Foundation

/// Real user directory (not that of a sandbox container).
func homeDirectory() -> String {
    if let entry = getpwuid(getuid()), let path = entry.pointee.pw_dir {
        return String(cString: path)
    }
    return NSHomeDirectory()
}

func report(_ text: String) {
    FileHandle.standardError.write(Data("devdeck-mcp: \(text)\n".utf8))
}

/// Executes tool calls in the app; starts it if needed.
/// The main loop below processes requests strictly one after another, hence without a lock.
final class AppRunner: MCPToolRunner, @unchecked Sendable {
    private let client = SocketClient {
        ConnectionData.read(from: ConnectionLog.connectionFile(home: homeDirectory()))
    }

    /// The name of the program that launched us; the main loop sets it before all tool calls.
    nonisolated(unsafe) private var clientName: String?

    func reportClient(_ name: String) { clientName = name }

    func call(_ name: String, _ input: JSONValue) async -> ToolResult {
        let request = ConnectionLog.request(tool: name, input: input, client: clientName)
        do {
            return try ConnectionLog.readResponse(try sendWithStart(request))
        } catch {
            report("Werkzeugaufruf fehlgeschlagen: \(error)")
            return .error("app_not_erreichbar",
                           "Dev Deck läuft nicht oder ist nicht erreichbar. Bitte den Nutzer, Dev Deck zu öffnen und ein Deck zu laden.")
        }
    }

    private func sendWithStart(_ request: String) throws -> String {
        do {
            return try client.send(request)
        } catch SocketError.noConnection {
            report("App nicht erreichbar – starte Dev Deck")
            startApp()
            for _ in 0..<20 {
                Thread.sleep(forTimeInterval: 0.5)
                if let response = try? client.send(request) { return response }
            }
            throw SocketError.noConnection
        }
    }

    /// Opens the app in whose bundle this helper program lies (…/DevDeck.app/Contents/MacOS/).
    private func startApp() {
        let program = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        let bundle = program.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = bundle.pathExtension == "app" ? ["-g", bundle.path] : ["-g", "-b", "com.example.devdeck"]
        try? process.run()
        process.waitUntilExit()
    }
}

let server = MCPServer(runner: AppRunner())
setvbuf(stdout, nil, _IOLBF, 0)

while let line = readLine(strippingNewline: true) {
    guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
    let semaphore = DispatchSemaphore(value: 0)
    nonisolated(unsafe) var response: String?
    // Detached: Top-level code runs on the Main Actor; a normal Task would there wait for the
    // blocked main thread (deadlock).
    Task.detached {
        response = await server.process(line: line)
        semaphore.signal()
    }
    semaphore.wait()
    if let response {
        print(response)
        fflush(stdout)
    }
}
