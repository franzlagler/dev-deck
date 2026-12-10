import Foundation

public enum ThemeBibliothekFehler: Error, Equatable {
    case standardUnveraenderlich
    case unbekannt(String)
}

/// How a deck's Theme copy relates to the library.
public enum ThemeStatus: Equatable, Sendable {
    case aktuell
    /// The library has a newer version of this Theme.
    case updateVerfuegbar(Theme)
    /// The Theme does not exist in the library (another deck's or deleted).
    case nichtInBibliothek
}

/// The app-wide collection of Themes. „Standard“ is a fixed part of it and is not stored.
public struct ThemeBibliothek: Equatable, Sendable, Codable {
    public static let standardKennung = "standard"

    /// Own Themes, without „Standard“.
    public private(set) var themes: [Theme] = []

    public init() {}

    /// All Themes: the fixed ones (Hell, Dunkel), then the own ones.
    public var alle: [Theme] { Self.fest + themes }

    public func theme(_ kennung: String) -> Theme? {
        alle.first { $0.kennung == kennung }
    }

    @discardableResult
    public mutating func neu(name: String) -> Theme {
        let theme = Theme(name: name)
        themes.append(theme)
        return theme
    }

    @discardableResult
    public mutating func dupliziere(_ kennung: String, name: String) throws -> Theme {
        guard let quelle = theme(kennung) else { throw ThemeBibliothekFehler.unbekannt(kennung) }
        var kopie = Theme(name: name, werte: quelle.werte, gestaltung: quelle.gestaltungswerte)
        kopie.hintergruende = quelle.hintergruende
        kopie.bilder = quelle.bilder
        themes.append(kopie)
        return kopie
    }

    /// Saves an edited version; the version rises.
    public mutating func speichere(_ theme: Theme) throws {
        guard !Self.istFest(theme.kennung) else { throw ThemeBibliothekFehler.standardUnveraenderlich }
        guard let index = themes.firstIndex(where: { $0.kennung == theme.kennung }) else {
            throw ThemeBibliothekFehler.unbekannt(theme.kennung)
        }
        var neu = theme
        neu.version = themes[index].version + 1
        neu.schemaVersion = TokenSchema.version
        themes[index] = neu
    }

    public mutating func benenne(_ kennung: String, in name: String) throws {
        guard var theme = theme(kennung) else { throw ThemeBibliothekFehler.unbekannt(kennung) }
        theme.name = name
        try speichere(theme)
    }

    public mutating func loesche(_ kennung: String) throws {
        guard !Self.istFest(kennung) else { throw ThemeBibliothekFehler.standardUnveraenderlich }
        themes.removeAll { $0.kennung == kennung }
    }

    /// Adopts a Theme from a deck unchanged (e.g. from a colleague), provided it is still missing.
    public mutating func uebernimm(_ theme: Theme) {
        guard self.theme(theme.kennung) == nil else { return }
        themes.append(theme)
    }

    /// Set a Theme's images from storage on load – without a new version, since they are not new (ADR 0028).
    public mutating func setzeGeladeneBilder(_ bilder: [String: Data], fuer kennung: String) {
        guard let index = themes.firstIndex(where: { $0.kennung == kennung }) else { return }
        themes[index].bilder = bilder
    }

    public func status(von kopie: Theme) -> ThemeStatus {
        guard let original = theme(kopie.kennung) else { return .nichtInBibliothek }
        return original.version > kopie.version ? .updateVerfuegbar(original) : .aktuell
    }
}

extension Theme {
    /// Card of a Theme in gallery and picker: font samples in title, running text and code font, below them
    /// accent, text, surface and two syntax colors as overlapping circles. Rendered with the real stylesheet;
    /// background and image are those of an ordinary slide, a placeholder image does not show them.
    /// The name sits below the card.
    public static var galeriefolie: Slide {
        let kreise = Self.galeriefarben.map { #"<span style="background: var(--\#($0))"></span>"# }.joined()
        return Slide(id: "galerie", html: """
        <style>
          section[aria-roledescription]:has(> .theme-card) { display: flex; flex-direction: column; justify-content: flex-end; padding: 120px 128px; }
          section[aria-roledescription]:has(> .theme-card) > img.placeholder { display: none; }
          .theme-card { position: relative; }
          .theme-card h2 { font-size: 168px; line-height: 1; margin: 0; }
          .theme-card p { font-size: 60px; line-height: 1.2; margin: 32px 0 0; color: var(--color-text-muted); }
          .theme-card p code { background: none; padding: 0; font-size: 1em; color: inherit; }
          .theme-card-colors { display: flex; margin-top: 64px; }
          .theme-card-colors span { box-sizing: border-box; width: 120px; height: 120px; border-radius: 50%; border: 10px solid var(--color-background); margin-right: -36px;
            box-shadow: inset 0 0 0 8px var(--color-text); }
        </style>
        <div class="theme-card">
        <h2>Aa Bb Cc</h2>
        <p><span>Aa Bb Cc</span> · <code>{ } =&gt; 0x1F</code></p>
        <div class="theme-card-colors" aria-hidden="true">\(kreise)</div>
        </div>
        """)
    }

    /// Colors of the gallery card, in this order.
    static let galeriefarben = ["color-accent", "color-text", "color-surface", "syntax-keyword", "syntax-string"]
}
