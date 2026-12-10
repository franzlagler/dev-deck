import Foundation

/// How text becomes readable on a background image – as one choice instead of veil, text color and box individually
/// (ADR 0029, ADR 0030). It sits on the slide's existing properties; nothing new is stored.
public enum Lesbarkeit: String, CaseIterable, Sendable {
    /// Veil in the background color over the image.
    case abgeschwaecht
    /// Unchanged image, light text color.
    case hell
    /// Unchanged image, dark text color.
    case dunkel
    /// Unchanged image, title in a box (only Titelfolie, Section and Statement).
    case kasten

    public var name: String {
        let name = switch self {
        case .abgeschwaecht: "Abgeschwächt"
        case .hell: "Hell auf Bild"
        case .dunkel: "Dunkel auf Bild"
        case .kasten: "Im Kasten"
        }
        return Lokalisierung.anzeige(name)
    }
}

extension Deck {
    /// The readability of the slide as it currently works; `nil` if it has no background image.
    /// „Automatisch“ is mapped to the computed light or dark color.
    public func lesbarkeit(fuer slide: Slide) -> Lesbarkeit? {
        guard bilddaten(fuer: slide) != nil else { return nil }
        if slide.wirksameFolienart != .standard, slide.titelImKasten { return .kasten }
        if theme.bildAbgeschwaecht(fuer: slide) { return .abgeschwaecht }
        guard let farbe = textfarbeAufBild(fuer: slide) else { return nil }
        return farbe == theme.hellUndDunkel.hell ? .hell : .dunkel
    }
}

extension Slide {
    /// The choices for this slide: the box exists only where the title is the content.
    public var angebot: [Lesbarkeit] {
        wirksameFolienart == .standard ? [.abgeschwaecht, .hell, .dunkel] : Lesbarkeit.allCases
    }

    /// Sets the choice. What matches the Theme stays empty, so the slide keeps following the Theme.
    public func mitLesbarkeit(_ wahl: Lesbarkeit, in theme: Theme) -> Slide {
        var neu = self.mitTitelImKasten(wahl == .kasten)
        let praefix = theme.bildPraefix(fuer: self)
        let themeSchleier = theme.gestaltung("\(praefix)-image-soften") != "off"
        let themeFarbe = BildTextfarbe(rawValue: theme.gestaltung("\(praefix)-image-color")) ?? .automatisch
        let schleier = wahl == .abgeschwaecht
        let farbe: BildTextfarbe? = switch wahl {
        case .hell: .hell
        case .dunkel: .dunkel
        case .abgeschwaecht, .kasten: nil
        }
        neu.bildAbschwaechen = schleier == themeSchleier ? nil : schleier
        neu.bildTextfarbe = farbe == themeFarbe ? nil : farbe
        return neu
    }

    /// Does the slide deviate from the Theme in veil, text color or box?
    public var weichtVomThemeAb: Bool {
        bildAbschwaechen != nil || bildTextfarbe != nil || (wirksameFolienart != .standard && titelImKasten)
    }

    /// Back to the Theme: no own veil, no own text color, no box.
    public func mitLesbarkeitDesThemes() -> Slide {
        var neu = mitTitelImKasten(false)
        neu.bildAbschwaechen = nil
        neu.bildTextfarbe = nil
        return neu
    }
}
