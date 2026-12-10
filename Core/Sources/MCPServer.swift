import Foundation

/// Führt einen Werkzeugaufruf auf dem aktiven Deck aus – in der App direkt, im Hilfsprogramm über den Socket.
public protocol MCPWerkzeugAusfuehrer: Sendable {
    func rufe(_ name: String, _ eingabe: JSONWert) async -> WerkzeugErgebnis
    /// Das Programm, das die Verbindung gestartet hat (`clientInfo.name` aus `initialize`).
    func meldeClient(_ name: String)
}

extension MCPWerkzeugAusfuehrer {
    public func meldeClient(_ name: String) {}
}

/// MCP-Server (JSON-RPC 2.0, eine Nachricht pro Zeile) für die Agent-Werkzeuge (ADR 0005).
public struct MCPServer: Sendable {
    public static let bevorzugteVersion = "2025-06-18"
    static let bekannteVersionen: Set<String> = ["2024-11-05", "2025-03-26", "2025-06-18", "2025-11-25"]

    private let ausfuehrer: any MCPWerkzeugAusfuehrer
    private let version: String

    public init(ausfuehrer: any MCPWerkzeugAusfuehrer, version: String = "0.1.0") {
        self.ausfuehrer = ausfuehrer
        self.version = version
    }

    /// Verarbeitet eine eingehende Zeile; liefert die Antwortzeile oder `nil` bei Benachrichtigungen.
    public func verarbeite(zeile: String) async -> String? {
        guard let nachricht = try? JSONWert.lies(zeile), nachricht.objekt != nil else {
            return Self.fehler(id: .null, code: -32700, meldung: "Parse error").zeichenkette()
        }
        guard let id = nachricht["id"] else { return nil } // Benachrichtigung
        let methode = nachricht["method"]?.text ?? ""
        let params = nachricht["params"] ?? [:]

        let antwort: JSONWert
        switch methode {
        case "initialize":
            if let client = params["clientInfo"]?["name"]?.text { ausfuehrer.meldeClient(client) }
            let gewuenscht = params["protocolVersion"]?.text ?? ""
            antwort = Self.ergebnis(id: id, [
                "protocolVersion": .text(Self.bekannteVersionen.contains(gewuenscht) ? gewuenscht : Self.bevorzugteVersion),
                "capabilities": ["tools": ["listChanged": false]],
                "serverInfo": ["name": "dev-deck", "title": .text(Produkt.name), "version": .text(version)],
                "instructions": .text(AgentKontext.systemPrompt),
            ])
        case "ping":
            antwort = Self.ergebnis(id: id, [:])
        case "tools/list":
            antwort = Self.ergebnis(id: id, ["tools": .liste(AgentWerkzeuge.definitionen.map(Self.mcpWerkzeug))])
        case "tools/call":
            guard let name = params["name"]?.text else {
                antwort = Self.fehler(id: id, code: -32602, meldung: "Invalid params: name fehlt")
                break
            }
            let e = await ausfuehrer.rufe(name, params["arguments"] ?? [:])
            antwort = Self.ergebnis(id: id, [
                "content": [["type": "text", "text": .text(e.inhalt.zeichenkette())]],
                "isError": .bool(e.istFehler),
            ])
        default:
            antwort = Self.fehler(id: id, code: -32601, meldung: "Method not found: \(methode)")
        }
        return antwort.zeichenkette()
    }

    /// Wandelt eine Werkzeugdefinition aus dem API-Format ins MCP-Format.
    static func mcpWerkzeug(_ definition: JSONWert) -> JSONWert {
        [
            "name": definition["name"] ?? "",
            "description": definition["description"] ?? "",
            "inputSchema": definition["input_schema"] ?? ["type": "object"],
        ]
    }

    private static func ergebnis(id: JSONWert, _ result: JSONWert) -> JSONWert {
        ["jsonrpc": "2.0", "id": id, "result": result]
    }

    private static func fehler(id: JSONWert, code: Int, meldung: String) -> JSONWert {
        ["jsonrpc": "2.0", "id": id, "error": ["code": .zahl(Double(code)), "message": .text(meldung)]]
    }
}

// MARK: - Verbindung App ↔ Hilfsprogramm

/// Zeilenprotokoll über den Unix-Socket zwischen `devdeck-mcp` und der App.
public enum Verbindungsprotokoll {
    /// Ordner für die Verbindungsdatei; die sandboxed App darf genau hier schreiben (ADR 0005).
    public static let ordnerName = ".devdeck"
    public static let dateiName = "verbindung.json"

    public static func verbindungsdatei(heim: String) -> String {
        "\(heim)/\(ordnerName)/\(dateiName)"
    }

    public static func anfrage(werkzeug: String, eingabe: JSONWert, client: String? = nil) -> String {
        (["werkzeug": .text(werkzeug), "eingabe": eingabe, "client": client.map { .text($0) } ?? .null] as JSONWert).zeichenkette()
    }

    public static func leseAnfrage(_ zeile: String) throws -> (werkzeug: String, eingabe: JSONWert, client: String?) {
        let json = try JSONWert.lies(zeile)
        guard let werkzeug = json["werkzeug"]?.text else { throw Eingabefehler(meldung: "werkzeug fehlt") }
        return (werkzeug, json["eingabe"] ?? [:], json["client"]?.text)
    }

    public static func antwort(_ e: WerkzeugErgebnis) -> String {
        ([
            "inhalt": e.inhalt,
            "ist_fehler": .bool(e.istFehler),
            "protokoll": e.protokoll.map { .text($0) } ?? .null,
        ] as JSONWert).zeichenkette()
    }

    public static func leseAntwort(_ zeile: String) throws -> WerkzeugErgebnis {
        let json = try JSONWert.lies(zeile)
        return WerkzeugErgebnis(inhalt: json["inhalt"] ?? .null,
                                istFehler: json["ist_fehler"]?.bool ?? true,
                                protokoll: json["protokoll"]?.text)
    }
}
