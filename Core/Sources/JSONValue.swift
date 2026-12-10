import Foundation

/// An arbitrary JSON value. Used for API messages that must be sent back
/// unchanged (e.g. thinking blocks with signature).
public enum JSONValue: Equatable, Sendable, Codable {
    case null
    case bool(Bool)
    case number(Double)
    case text(String)
    case list([JSONValue])
    case object([String: JSONValue])

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let z = try? c.decode(Double.self) { self = .number(z) }
        else if let t = try? c.decode(String.self) { self = .text(t) }
        else if let l = try? c.decode([JSONValue].self) { self = .list(l) }
        else { self = .object(try c.decode([String: JSONValue].self)) }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let b): try c.encode(b)
        case .number(let z):
            if z.rounded() == z, abs(z) < 1e15 { try c.encode(Int64(z)) } else { try c.encode(z) }
        case .text(let t): try c.encode(t)
        case .list(let l): try c.encode(l)
        case .object(let o): try c.encode(o)
        }
    }

    // MARK: Access

    public subscript(_ key: String) -> JSONValue? {
        if case .object(let o) = self { o[key] } else { nil }
    }

    public var text: String? { if case .text(let t) = self { t } else { nil } }
    public var list: [JSONValue]? { if case .list(let l) = self { l } else { nil } }
    public var object: [String: JSONValue]? { if case .object(let o) = self { o } else { nil } }
    public var number: Double? { if case .number(let z) = self { z } else { nil } }
    public var bool: Bool? { if case .bool(let b) = self { b } else { nil } }

    // MARK: Conversion

    public static func read(_ data: Data) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: data)
    }

    public static func read(_ text: String) throws -> JSONValue {
        try read(Data(text.utf8))
    }

    public func data(sorted: Bool = false) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = sorted ? [.sortedKeys, .withoutEscapingSlashes] : [.withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    public func string(sorted: Bool = true) -> String {
        (try? data(sorted: sorted)).map { String(decoding: $0, as: UTF8.self) } ?? "null"
    }
}

extension JSONValue: ExpressibleByStringLiteral, ExpressibleByBooleanLiteral, ExpressibleByIntegerLiteral,
    ExpressibleByArrayLiteral, ExpressibleByDictionaryLiteral, ExpressibleByNilLiteral {
    public init(stringLiteral value: String) { self = .text(value) }
    public init(booleanLiteral value: Bool) { self = .bool(value) }
    public init(integerLiteral value: Int) { self = .number(Double(value)) }
    public init(arrayLiteral elements: JSONValue...) { self = .list(elements) }
    public init(dictionaryLiteral elements: (String, JSONValue)...) {
        self = .object(Dictionary(elements, uniquingKeysWith: { $1 }))
    }
    public init(nilLiteral: ()) { self = .null }
}
