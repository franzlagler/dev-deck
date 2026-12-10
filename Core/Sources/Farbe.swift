import Foundation

/// Eine deckende sRGB-Farbe, wie sie Farb-Tokens eines Themes haben.
public struct Farbe: Equatable, Hashable, Sendable {
    public let rot: Int
    public let gruen: Int
    public let blau: Int

    public init(rot: Int, gruen: Int, blau: Int) {
        self.rot = rot
        self.gruen = gruen
        self.blau = blau
    }

    /// Liest `#rgb`, `#rrggbb` und `rgb(r, g, b)` bzw. `rgb(r g b)`. Andere Formen gelten als ungültig,
    /// damit der Kontrast jedes Farb-Tokens eindeutig berechenbar bleibt.
    public init?(css: String) {
        let text = css.trimmingCharacters(in: .whitespaces).lowercased()
        if text.hasPrefix("#") {
            let hex = Array(text.dropFirst())
            let voll: [Character]
            switch hex.count {
            case 3: voll = hex.flatMap { [$0, $0] }
            case 6: voll = hex
            default: return nil
            }
            guard let wert = Int(String(voll), radix: 16) else { return nil }
            self.init(rot: (wert >> 16) & 0xff, gruen: (wert >> 8) & 0xff, blau: wert & 0xff)
            return
        }
        if text.hasPrefix("rgb("), text.hasSuffix(")") {
            let teile = text.dropFirst(4).dropLast()
                .split { $0 == "," || $0 == " " }
                .compactMap { Int($0) }
            guard teile.count == 3, teile.allSatisfy({ (0...255).contains($0) }) else { return nil }
            self.init(rot: teile[0], gruen: teile[1], blau: teile[2])
            return
        }
        return nil
    }

    public var hex: String {
        String(format: "#%02x%02x%02x", rot, gruen, blau)
    }

    /// Relative Leuchtdichte nach WCAG 2.1.
    public var leuchtdichte: Double {
        func kanal(_ wert: Int) -> Double {
            let c = Double(wert) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * kanal(rot) + 0.7152 * kanal(gruen) + 0.0722 * kanal(blau)
    }

    /// Kontrastverhältnis nach WCAG 2.1, zwischen 1 und 21.
    public func kontrast(zu andere: Farbe) -> Double {
        let (hell, dunkel) = (max(leuchtdichte, andere.leuchtdichte), min(leuchtdichte, andere.leuchtdichte))
        return (hell + 0.05) / (dunkel + 0.05)
    }
}
