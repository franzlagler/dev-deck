import Foundation

/// Der Unterschied eines mitgelieferten Themes zu seinem Original im Quelltext (ADR 0060).
public struct ThemeAenderung: Codable, Equatable, Sendable {
    public var werte: [String: String] = [:]
    /// Tokens, die das Original hat und das geänderte Theme nicht mehr.
    public var entfernt: Set<String> = []
    public var gestaltung: [String: String] = [:]
    public var gestaltungEntfernt: Set<String> = []
    public var hintergruende: [String: Hintergrund] = [:]
    public var hintergruendeEntfernt: Set<String> = []
    /// Zählt die Änderungen; die Version des Themes steigt mit, damit Decks das Update angeboten bekommen.
    public var revision = 0

    var istLeer: Bool {
        werte.isEmpty && entfernt.isEmpty && gestaltung.isEmpty && gestaltungEntfernt.isEmpty
            && hintergruende.isEmpty && hintergruendeEntfernt.isEmpty
    }

    init() {}

    init(neu: Theme, original: Theme) {
        werte = neu.werte.filter { original.werte[$0.key] != $0.value }
        entfernt = Set(original.werte.keys).subtracting(neu.werte.keys)
        gestaltung = neu.gestaltungswerte.filter { original.gestaltungswerte[$0.key] != $0.value }
        gestaltungEntfernt = Set(original.gestaltungswerte.keys).subtracting(neu.gestaltungswerte.keys)
        hintergruende = neu.hintergruende.filter { original.hintergruende[$0.key] != $0.value }
        hintergruendeEntfernt = Set(original.hintergruende.keys).subtracting(neu.hintergruende.keys)
    }

    func angewandt(auf theme: Theme) -> Theme {
        var t = theme
        t.version += revision
        for k in entfernt { t.werte[k] = nil }
        t.werte.merge(werte) { $1 }
        for k in gestaltungEntfernt { t.gestaltungswerte[k] = nil }
        t.gestaltungswerte.merge(gestaltung) { $1 }
        for k in hintergruendeEntfernt { t.hintergruende[k] = nil }
        t.hintergruende.merge(hintergruende) { $1 }
        return t
    }
}

/// Die Änderungen an den mitgelieferten Themes, nach Kennung. Sie gelten wie die Werte im Quelltext, bis sie dort übernommen sind.
public struct ThemeAenderungen: Codable, Equatable, Sendable {
    public private(set) var nachKennung: [String: ThemeAenderung] = [:]

    public init() {}

    public init(daten: Data) throws {
        self = try JSONDecoder().decode(Self.self, from: daten)
    }

    public var daten: Data { (try? JSONEncoder().encode(self)) ?? Data() }

    public var istLeer: Bool { nachKennung.isEmpty }

    /// Merkt sich, was `neu` vom Original unterscheidet; ohne Unterschied entfällt der Eintrag.
    public mutating func speichere(_ neu: Theme, original: Theme) {
        var a = ThemeAenderung(neu: neu, original: original)
        a.revision = (nachKennung[original.kennung]?.revision ?? 0) + 1
        nachKennung[original.kennung] = a.istLeer ? nil : a
    }

    public mutating func setzeZurueck(_ kennung: String) { nachKennung[kennung] = nil }

    public func angewandt(auf original: Theme) -> Theme {
        nachKennung[original.kennung]?.angewandt(auf: original) ?? original
    }

    /// Die Änderungen als Text zum Weitergeben: je Theme die geänderten Tokens und Gestaltungsoptionen.
    public func kopiertext() -> String {
        let reihenfolge = ThemeBibliothek.festeOriginale
        return reihenfolge.compactMap { original -> String? in
            guard let a = nachKennung[original.kennung] else { return nil }
            func zeilen(_ titel: String, _ tabelle: [String: String], _ entfernt: Set<String>) -> [String] {
                guard !tabelle.isEmpty || !entfernt.isEmpty else { return [] }
                return [titel + ":"]
                    + tabelle.keys.sorted().map { "  \"\($0)\": \"\(tabelle[$0] ?? "")\"," }
                    + entfernt.sorted().map { "  entfernt: \"\($0)\"" }
            }
            let teile = zeilen("Werte", a.werte, a.entfernt) + zeilen("Gestaltung", a.gestaltung, a.gestaltungEntfernt)
                + (a.hintergruende.isEmpty && a.hintergruendeEntfernt.isEmpty ? [] : ["Hintergründe: \(a.hintergruende.keys.sorted().joined(separator: ", "))"])
            return (["Theme \(original.name) (\(original.kennung))"] + teile).joined(separator: "\n")
        }.joined(separator: "\n\n")
    }
}

/// Die Änderungen, die gerade gelten. Die App setzt sie beim Start und nach jeder Änderung.
public enum ThemeUeberschreibungen {
    private static let sperre = NSLock()
    nonisolated(unsafe) private static var gespeichert = ThemeAenderungen()

    /// Für Tests: gilt statt der gespeicherten Änderungen, nur im eigenen Task.
    @TaskLocal public static var ersatz: ThemeAenderungen?

    public static var aktuell: ThemeAenderungen {
        if let ersatz { return ersatz }
        sperre.lock()
        defer { sperre.unlock() }
        return gespeichert
    }

    public static func setze(_ neu: ThemeAenderungen) {
        sperre.lock()
        gespeichert = neu
        sperre.unlock()
    }
}
