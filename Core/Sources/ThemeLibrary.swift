import Foundation

public enum ThemeLibraryError: Error, Equatable {
    case standardImmutable
    case unknown(String)
}

/// How a deck's Theme copy relates to the library.
public enum ThemeStatus: Equatable, Sendable {
    case current
    /// The library has a newer version of this Theme.
    case updateAvailable(Theme)
    /// The Theme does not exist in the library (another deck's or deleted).
    case notInLibrary
}

/// The app-wide collection of Themes. “Standard” is a fixed part of it and is not stored.
public struct ThemeLibrary: Equatable, Sendable, Codable {
    public static let standardIdentifier = "standard"

    /// Own Themes, without “Standard”.
    public private(set) var themes: [Theme] = []

    public init() {}

    /// All Themes: the fixed ones (Hell, Dunkel), then the own ones.
    public var all: [Theme] { Self.fixed + themes }

    public func theme(_ identifier: String) -> Theme? {
        all.first { $0.identifier == identifier }
    }

    @discardableResult
    public mutating func new(name: String) -> Theme {
        let theme = Theme(name: name)
        themes.append(theme)
        return theme
    }

    @discardableResult
    public mutating func duplicate(_ identifier: String, name: String) throws -> Theme {
        guard let source = theme(identifier) else { throw ThemeLibraryError.unknown(identifier) }
        var copy = Theme(name: name, values: source.values, design: source.designValues)
        copy.backgrounds = source.backgrounds
        copy.images = source.images
        themes.append(copy)
        return copy
    }

    /// Saves an edited version; the version rises.
    public mutating func save(_ theme: Theme) throws {
        guard !Self.isFixed(theme.identifier) else { throw ThemeLibraryError.standardImmutable }
        guard let index = themes.firstIndex(where: { $0.identifier == theme.identifier }) else {
            throw ThemeLibraryError.unknown(theme.identifier)
        }
        var new = theme
        new.version = themes[index].version + 1
        new.schemaVersion = TokenSchema.version
        themes[index] = new
    }

    public mutating func rename(_ identifier: String, in name: String) throws {
        guard var theme = theme(identifier) else { throw ThemeLibraryError.unknown(identifier) }
        theme.name = name
        try save(theme)
    }

    public mutating func delete(_ identifier: String) throws {
        guard !Self.isFixed(identifier) else { throw ThemeLibraryError.standardImmutable }
        themes.removeAll { $0.identifier == identifier }
    }

    /// Adopts a Theme from a deck unchanged (e.g. from a colleague), provided it is still missing.
    public mutating func adopt(_ theme: Theme) {
        guard self.theme(theme.identifier) == nil else { return }
        themes.append(theme)
    }

    /// Set a Theme's images from storage on load – without a new version, since they are not new (ADR 0028).
    public mutating func setLoadedImages(_ images: [String: Data], `for` identifier: String) {
        guard let index = themes.firstIndex(where: { $0.identifier == identifier }) else { return }
        themes[index].images = images
    }

    public func status(of copy: Theme) -> ThemeStatus {
        guard let original = theme(copy.identifier) else { return .notInLibrary }
        return original.version > copy.version ? .updateAvailable(original) : .current
    }
}

extension Theme {
    /// Card of a Theme in gallery and picker: font samples in title, running text and code font, below them
    /// accent, text, surface and two syntax colors as overlapping circles. Rendered with the real stylesheet;
    /// background and image are those of an ordinary slide, a placeholder image does not show them.
    /// The name sits below the card.
    public static var gallerySlide: Slide {
        let circles = Self.galleryColors.map { #"<span style="background: var(--\#($0))"></span>"# }.joined()
        return Slide(id: "gallery", html: """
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
        <div class="theme-card-colors" aria-hidden="true">\(circles)</div>
        </div>
        """)
    }

    /// Colors of the gallery card, in this order.
    static let galleryColors = ["color-accent", "color-text", "color-surface", "syntax-keyword", "syntax-string"]
}
