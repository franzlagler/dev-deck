import Foundation

/// The difference of a bundled Theme from its original in the source code (ADR 0060).
public struct ThemeChange: Codable, Equatable, Sendable {
    public var values: [String: String] = [:]
    /// Tokens that the original has and the changed Theme no longer has.
    public var removed: Set<String> = []
    public var design: [String: String] = [:]
    public var designRemoved: Set<String> = []
    public var backgrounds: [String: Background] = [:]
    public var backgroundsRemoved: Set<String> = []
    /// Counts the changes; the Theme's version rises with them so that decks are offered the update.
    public var revision = 0

    var isEmpty: Bool {
        values.isEmpty && removed.isEmpty && design.isEmpty && designRemoved.isEmpty
            && backgrounds.isEmpty && backgroundsRemoved.isEmpty
    }

    init() {}

    init(new: Theme, original: Theme) {
        values = new.values.filter { original.values[$0.key] != $0.value }
        removed = Set(original.values.keys).subtracting(new.values.keys)
        design = new.designValues.filter { original.designValues[$0.key] != $0.value }
        designRemoved = Set(original.designValues.keys).subtracting(new.designValues.keys)
        backgrounds = new.backgrounds.filter { original.backgrounds[$0.key] != $0.value }
        backgroundsRemoved = Set(original.backgrounds.keys).subtracting(new.backgrounds.keys)
    }

    func applied(on theme: Theme) -> Theme {
        var t = theme
        t.version += revision
        for k in removed { t.values[k] = nil }
        t.values.merge(values) { $1 }
        for k in designRemoved { t.designValues[k] = nil }
        t.designValues.merge(design) { $1 }
        for k in backgroundsRemoved { t.backgrounds[k] = nil }
        t.backgrounds.merge(backgrounds) { $1 }
        return t
    }
}

/// The changes to the bundled Themes, by identifier. They apply like the values in the source code until they are adopted there.
public struct ThemeChanges: Codable, Equatable, Sendable {
    public private(set) var byIdentifier: [String: ThemeChange] = [:]

    public init() {}

    public init(data: Data) throws {
        self = try JSONDecoder().decode(Self.self, from: data)
    }

    public var data: Data { (try? JSONEncoder().encode(self)) ?? Data() }

    public var isEmpty: Bool { byIdentifier.isEmpty }

    /// Remembers what `neu` differs from the original in; without a difference the entry is dropped.
    public mutating func save(_ new: Theme, original: Theme) {
        var a = ThemeChange(new: new, original: original)
        a.revision = (byIdentifier[original.identifier]?.revision ?? 0) + 1
        byIdentifier[original.identifier] = a.isEmpty ? nil : a
    }

    public mutating func setBack(_ identifier: String) { byIdentifier[identifier] = nil }

    public func applied(on original: Theme) -> Theme {
        byIdentifier[original.identifier]?.applied(on: original) ?? original
    }

    /// The changes as text for passing on: per Theme the changed Tokens and Gestaltungsoptionen.
    public func copyText() -> String {
        let order = ThemeLibrary.fixedOriginals
        return order.compactMap { original -> String? in
            guard let a = byIdentifier[original.identifier] else { return nil }
            func lines(_ title: String, _ table: [String: String], _ removed: Set<String>) -> [String] {
                guard !table.isEmpty || !removed.isEmpty else { return [] }
                return [title + ":"]
                    + table.keys.sorted().map { "  \"\($0)\": \"\(table[$0] ?? "")\"," }
                    + removed.sorted().map { "  entfernt: \"\($0)\"" }
            }
            let parts = lines("Values", a.values, a.removed) + lines("Design", a.design, a.designRemoved)
                + (a.backgrounds.isEmpty && a.backgroundsRemoved.isEmpty ? [] : ["Hintergründe: \(a.backgrounds.keys.sorted().joined(separator: ", "))"])
            return (["Theme \(original.name) (\(original.identifier))"] + parts).joined(separator: "\n")
        }.joined(separator: "\n\n")
    }
}

/// The changes currently in effect. The app sets them at startup and after every change.
public enum ThemeOverrides {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var stored = ThemeChanges()

    /// For tests: applies instead of the stored changes, only in the own task.
    @TaskLocal public static var replacement: ThemeChanges?

    public static var current: ThemeChanges {
        if let replacement { return replacement }
        lock.lock()
        defer { lock.unlock() }
        return stored
    }

    public static func set(_ new: ThemeChanges) {
        lock.lock()
        stored = new
        lock.unlock()
    }
}
