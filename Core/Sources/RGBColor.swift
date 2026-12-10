import Foundation

/// An opaque sRGB color, like the color tokens of a Theme.
public struct RGBColor: Equatable, Hashable, Sendable {
    public let red: Int
    public let green: Int
    public let blue: Int

    public init(red: Int, green: Int, blue: Int) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Reads `#rgb`, `#rrggbb` and `rgb(r, g, b)` or `rgb(r g b)`. Other forms are invalid,
    /// so that the contrast of every color token can be computed unambiguously.
    public init?(css: String) {
        let text = css.trimmingCharacters(in: .whitespaces).lowercased()
        if text.hasPrefix("#") {
            let hex = Array(text.dropFirst())
            let full: [Character]
            switch hex.count {
            case 3: full = hex.flatMap { [$0, $0] }
            case 6: full = hex
            default: return nil
            }
            guard let value = Int(String(full), radix: 16) else { return nil }
            self.init(red: (value >> 16) & 0xff, green: (value >> 8) & 0xff, blue: value & 0xff)
            return
        }
        if text.hasPrefix("rgb("), text.hasSuffix(")") {
            let parts = text.dropFirst(4).dropLast()
                .split { $0 == "," || $0 == " " }
                .compactMap { Int($0) }
            guard parts.count == 3, parts.allSatisfy({ (0...255).contains($0) }) else { return nil }
            self.init(red: parts[0], green: parts[1], blue: parts[2])
            return
        }
        return nil
    }

    public var hex: String {
        String(format: "#%02x%02x%02x", red, green, blue)
    }

    /// Relative luminance according to WCAG 2.1.
    public var luminance: Double {
        func channel(_ value: Int) -> Double {
            let c = Double(value) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(red) + 0.7152 * channel(green) + 0.0722 * channel(blue)
    }

    /// Contrast ratio according to WCAG 2.1, between 1 and 21.
    public func contrast(to other: RGBColor) -> Double {
        let (light, dark) = (max(luminance, other.luminance), min(luminance, other.luminance))
        return (light + 0.05) / (dark + 0.05)
    }
}
