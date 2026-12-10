import Foundation

/// Executes a tool call on the active deck – directly in the app, via the socket in the helper program.
public protocol MCPToolRunner: Sendable {
    func call(_ name: String, _ input: JSONValue) async -> ToolResult
    /// The program that started the connection (`clientInfo.name` from `initialize`).
    func reportClient(_ name: String)
}

extension MCPToolRunner {
    public func reportClient(_ name: String) {}
}

/// MCP server (JSON-RPC 2.0, one message per line) for the agent tools (ADR 0005).
public struct MCPServer: Sendable {
    public static let preferredVersion = "2025-06-18"
    static let knownVersions: Set<String> = ["2024-11-05", "2025-03-26", "2025-06-18", "2025-11-25"]

    private let runner: any MCPToolRunner
    private let version: String

    public init(runner: any MCPToolRunner, version: String = "0.1.0") {
        self.runner = runner
        self.version = version
    }

    /// Processes an incoming line; returns the response line, or `nil` for notifications.
    public func process(line: String) async -> String? {
        guard let message = try? JSONValue.read(line), message.object != nil else {
            return Self.error(id: .null, code: -32700, message: "Parse error").string()
        }
        guard let id = message["id"] else { return nil } // notification
        let method = message["method"]?.text ?? ""
        let params = message["params"] ?? [:]

        let response: JSONValue
        switch method {
        case "initialize":
            if let client = params["clientInfo"]?["name"]?.text { runner.reportClient(client) }
            let requested = params["protocolVersion"]?.text ?? ""
            response = Self.result(id: id, [
                "protocolVersion": .text(Self.knownVersions.contains(requested) ? requested : Self.preferredVersion),
                "capabilities": ["tools": ["listChanged": false]],
                "serverInfo": ["name": "dev-deck", "title": .text(Product.name), "version": .text(version)],
                "instructions": .text(AgentContext.systemPrompt),
            ])
        case "ping":
            response = Self.result(id: id, [:])
        case "tools/list":
            response = Self.result(id: id, ["tools": .list(AgentTools.definitions.map(Self.mcpTool))])
        case "tools/call":
            guard let name = params["name"]?.text else {
                response = Self.error(id: id, code: -32602, message: "Invalid params: name is missing")
                break
            }
            let e = await runner.call(name, params["arguments"] ?? [:])
            response = Self.result(id: id, [
                "content": [["type": "text", "text": .text(e.content.string())]],
                "isError": .bool(e.isError),
            ])
        default:
            response = Self.error(id: id, code: -32601, message: "Method not found: \(method)")
        }
        return response.string()
    }

    /// Converts a tool definition from the API format to the MCP format.
    static func mcpTool(_ definition: JSONValue) -> JSONValue {
        [
            "name": definition["name"] ?? "",
            "description": definition["description"] ?? "",
            "inputSchema": definition["input_schema"] ?? ["type": "object"],
        ]
    }

    private static func result(id: JSONValue, _ result: JSONValue) -> JSONValue {
        ["jsonrpc": "2.0", "id": id, "result": result]
    }

    private static func error(id: JSONValue, code: Int, message: String) -> JSONValue {
        ["jsonrpc": "2.0", "id": id, "error": ["code": .number(Double(code)), "message": .text(message)]]
    }
}

// MARK: - Connection app ↔ helper program

/// Line protocol over the Unix socket between `devdeck-mcp` and the app.
public enum ConnectionLog {
    /// Folder for the connection file; the sandboxed app may write exactly here (ADR 0005).
    public static let folderName = ".devdeck"
    public static let fileName = "connection.json"

    public static func connectionFile(home: String) -> String {
        "\(home)/\(folderName)/\(fileName)"
    }

    public static func request(tool: String, input: JSONValue, client: String? = nil) -> String {
        (["tool": .text(tool), "input": input, "client": client.map { .text($0) } ?? .null] as JSONValue).string()
    }

    public static func readRequest(_ line: String) throws -> (tool: String, input: JSONValue, client: String?) {
        let json = try JSONValue.read(line)
        guard let tool = json["tool"]?.text else { throw InputError(message: "tool is missing") }
        return (tool, json["input"] ?? [:], json["client"]?.text)
    }

    public static func response(_ e: ToolResult) -> String {
        ([
            "content": e.content,
            "is_error": .bool(e.isError),
            "logger": e.logger.map { .text($0) } ?? .null,
        ] as JSONValue).string()
    }

    public static func readResponse(_ line: String) throws -> ToolResult {
        let json = try JSONValue.read(line)
        return ToolResult(content: json["content"] ?? .null,
                                isError: json["is_error"]?.bool ?? true,
                                logger: json["logger"]?.text)
    }
}
