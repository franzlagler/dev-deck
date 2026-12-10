import Foundation

/// Wie Text auf einem Hintergrundbild lesbar wird – als eine Wahl statt Schleier, Textfarbe und Kasten einzeln
/// (ADR 0029, ADR 0030). Sie liegt auf den bestehenden Eigenschaften der Folie; gespeichert wird nichts Neues.
public enum Lesbarkeit: String, CaseIterable, Sendable {
    /// Schleier in der Hintergrundfarbe über dem Bild.
    case abgeschwaecht
    /// Unverändertes Bild, helle Textfarbe.
    case hell
    /// Unverändertes Bild, dunkle Textfarbe.
    case dunkel
    /// Unverändertes Bild, Titel im Kasten (nur Titelfolie, Section und Statement).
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
    /// Die Lesbarkeit der Folie, wie sie jetzt wirkt; `nil`, wenn sie kein Hintergrundbild hat.
    /// „Automatisch“ wird auf die errechnete helle oder dunkle Farbe abgebildet.
    public func lesbarkeit(fuer slide: Slide) -> Lesbarkeit? {
        guard bilddaten(fuer: slide) != nil else { return nil }
        if slide.wirksameFolienart != .standard, slide.titelImKasten { return .kasten }
        if theme.bildAbgeschwaecht(fuer: slide) { return .abgeschwaecht }
        guard let farbe = textfarbeAufBild(fuer: slide) else { return nil }
        return farbe == theme.hellUndDunkel.hell ? .hell : .dunkel
    }
}

extension Slide {
    /// Die Wahlmöglichkeiten dieser Folie: den Kasten gibt es nur dort, wo der Titel der Inhalt ist.
    public var angebot: [Lesbarkeit] {
        wirksameFolienart == .standard ? [.abgeschwaecht, .hell, .dunkel] : Lesbarkeit.allCases
    }

    /// Setzt die Wahl. Was dem Theme entspricht, bleibt leer, damit die Folie dem Theme weiter folgt.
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

    /// Weicht die Folie in Schleier, Textfarbe oder Kasten vom Theme ab?
    public var weichtVomThemeAb: Bool {
        bildAbschwaechen != nil || bildTextfarbe != nil || (wirksameFolienart != .standard && titelImKasten)
    }

    /// Zurück zum Theme: kein eigener Schleier, keine eigene Textfarbe, kein Kasten.
    public func mitLesbarkeitDesThemes() -> Slide {
        var neu = mitTitelImKasten(false)
        neu.bildAbschwaechen = nil
        neu.bildTextfarbe = nil
        return neu
    }
}
