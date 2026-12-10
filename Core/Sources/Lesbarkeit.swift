import Foundation

/// How text becomes readable on a background image – as one choice instead of veil, text color and box individually
/// (ADR 0029, ADR 0030). It sits on the slide's existing properties; nothing new is stored.
public enum Legibility: String, CaseIterable, Sendable {
    /// Veil in the background color over the image.
    case faded
    /// Unchanged image, light text color.
    case light
    /// Unchanged image, dark text color.
    case dark
    /// Unchanged image, title in a box (only Titelfolie, Section and Statement).
    case box

    public var name: String {
        let name = switch self {
        case .faded: "Abgeschwächt"
        case .light: "Hell auf Bild"
        case .dark: "Dunkel auf Bild"
        case .box: "Im Kasten"
        }
        return Localization.display(name)
    }
}

extension Deck {
    /// The readability of the slide as it currently works; `nil` if it has no background image.
    /// „Automatisch“ is mapped to the computed light or dark color.
    public func legibility(`for` slide: Slide) -> Legibility? {
        guard imageData(for: slide) != nil else { return nil }
        if slide.effectiveSlideType != .standard, slide.titleInBox { return .box }
        if theme.imageFaded(for: slide) { return .faded }
        guard let color = textColorOnImage(for: slide) else { return nil }
        return color == theme.lightAndDark.light ? .light : .dark
    }
}

extension Slide {
    /// The choices for this slide: the box exists only where the title is the content.
    public var offer: [Legibility] {
        effectiveSlideType == .standard ? [.faded, .light, .dark] : Legibility.allCases
    }

    /// Sets the choice. What matches the Theme stays empty, so the slide keeps following the Theme.
    public func withLegibility(_ choice: Legibility, in theme: Theme) -> Slide {
        var new = self.withTitleInBox(choice == .box)
        let prefix = theme.imagePrefix(for: self)
        let themeVeil = theme.design("\(prefix)-image-soften") != "off"
        let themeColor = ImageTextColor(rawValue: theme.design("\(prefix)-image-color")) ?? .automatically
        let veil = choice == .faded
        let color: ImageTextColor? = switch choice {
        case .light: .light
        case .dark: .dark
        case .faded, .box: nil
        }
        new.imageFade = veil == themeVeil ? nil : veil
        new.imageTextColor = color == themeColor ? nil : color
        return new
    }

    /// Does the slide deviate from the Theme in veil, text color or box?
    public var deviatesFromTheThemeFrom: Bool {
        imageFade != nil || imageTextColor != nil || (effectiveSlideType != .standard && titleInBox)
    }

    /// Back to the Theme: no own veil, no own text color, no box.
    public func withLegibilityOfTheThemes() -> Slide {
        var new = withTitleInBox(false)
        new.imageFade = nil
        new.imageTextColor = nil
        return new
    }
}
