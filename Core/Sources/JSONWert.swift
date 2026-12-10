import Foundation

/// Ein beliebiger JSON-Wert. Wird für API-Nachrichten verwendet, die unverändert
/// zurückgeschickt werden müssen (z. B. Denkblöcke mit Signatur).
public enum JSONWert: Equatable, Sendable, Codable {
    case null
    case bool(Bool)
    case zahl(Double)
    case text(String)
    case liste([JSONWert])
    case objekt([String: JSONWert])

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let z = try? c.decode(Double.self) { self = .zahl(z) }
        else if let t = try? c.decode(String.self) { self = .text(t) }
        else if let l = try? c.decode([JSONWert].self) { self = .liste(l) }
        else { self = .objekt(try c.decode([String: JSONWert].self)) }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let b): try c.encode(b)
        case .zahl(let z):
            if z.rounded() == z, abs(z) < 1e15 { try c.encode(Int64(z)) } else { try c.encode(z) }
        case .text(let t): try c.encode(t)
        case .liste(let l): try c.encode(l)
        case .objekt(let o): try c.encode(o)
        }
    }

    // MARK: Zugriff

    public subscript(_ schluessel: String) -> JSONWert? {
        if case .objekt(let o) = self { o[schluessel] } else { nil }
    }

    public var text: String? { if case .text(let t) = self { t } else { nil } }
    public var liste: [JSONWert]? { if case .liste(let l) = self { l } else { nil } }
    public var objekt: [String: JSONWert]? { if case .objekt(let o) = self { o } else { nil } }
    public var zahl: Double? { if case .zahl(let z) = self { z } else { nil } }
    public var bool: Bool? { if case .bool(let b) = self { b } else { nil } }

    // MARK: Umwandlung

    public static func lies(_ daten: Data) throws -> JSONWert {
        try JSONDecoder().decode(JSONWert.self, from: daten)
    }

    public static func lies(_ text: String) throws -> JSONWert {
        try lies(Data(text.utf8))
    }

    public func daten(sortiert: Bool = false) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = sortiert ? [.sortedKeys, .withoutEscapingSlashes] : [.withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    public func zeichenkette(sortiert: Bool = true) -> String {
        (try? daten(sortiert: sortiert)).map { String(decoding: $0, as: UTF8.self) } ?? "null"
    }
}

extension JSONWert: ExpressibleByStringLiteral, ExpressibleByBooleanLiteral, ExpressibleByIntegerLiteral,
    ExpressibleByArrayLiteral, ExpressibleByDictionaryLiteral, ExpressibleByNilLiteral {
    public init(stringLiteral value: String) { self = .text(value) }
    public init(booleanLiteral value: Bool) { self = .bool(value) }
    public init(integerLiteral value: Int) { self = .zahl(Double(value)) }
    public init(arrayLiteral elements: JSONWert...) { self = .liste(elements) }
    public init(dictionaryLiteral elements: (String, JSONWert)...) {
        self = .objekt(Dictionary(elements, uniquingKeysWith: { $1 }))
    }
    public init(nilLiteral: ()) { self = .null }
}
