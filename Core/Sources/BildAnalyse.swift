import CoreGraphics
import Foundation
import ImageIO

/// Luminances of an image (ADR 0029), downscaled to at most 320 px: fine enough that text or patterns in the image
/// do not blur into a medium gray. The worst 2 % of pixels count as noise.
public struct BildRaster: Sendable {
    public let breite: Int
    public let hoehe: Int
    /// Relative luminance per WCAG for each cell, row by row from the top left.
    public let leuchtdichten: [Double]

    /// Share of the area in the region (fractions 0…1, y from the top) on which a color has at least this contrast.
    /// For images with light and dark zones this says more than the worst point.
    public func lesbarerAnteil(_ farbe: Farbe, ab kontrast: Double = 4.5, x0: Double, y0: Double, x1: Double, y1: Double) -> Double {
        let l = farbe.leuchtdichte
        let xs = max(0, Int((x0 * Double(breite)).rounded(.down)))..<min(breite, Int((x1 * Double(breite)).rounded(.up)))
        let ys = max(0, Int((y0 * Double(hoehe)).rounded(.down)))..<min(hoehe, Int((y1 * Double(hoehe)).rounded(.up)))
        var gut = 0, alle = 0
        for y in ys {
            for x in xs {
                let z = leuchtdichten[y * breite + x]
                if (max(l, z) + 0.05) / (min(l, z) + 0.05) >= kontrast { gut += 1 }
                alle += 1
            }
        }
        return alle == 0 ? 0 : Double(gut) / Double(alle)
    }

    /// Worst contrast of a color against the image in the region (fractions 0…1, y from the top), excluding the worst
    /// 2 % of pixels (noise, isolated highlights).
    public func schlechtesterKontrast(_ farbe: Farbe, x0: Double, y0: Double, x1: Double, y1: Double) -> Double {
        let l = farbe.leuchtdichte
        let xs = max(0, Int((x0 * Double(breite)).rounded(.down)))..<min(breite, Int((x1 * Double(breite)).rounded(.up)))
        let ys = max(0, Int((y0 * Double(hoehe)).rounded(.down)))..<min(hoehe, Int((y1 * Double(hoehe)).rounded(.up)))
        // Count contrasts in steps of 0.05 instead of sorting: fast even for large regions.
        var stufen = [Int](repeating: 0, count: 421)
        var anzahl = 0
        for y in ys {
            for x in xs {
                let z = leuchtdichten[y * breite + x]
                let k = (max(l, z) + 0.05) / (min(l, z) + 0.05)
                stufen[min(420, Int(k * 20))] += 1
                anzahl += 1
            }
        }
        guard anzahl > 0 else { return 21 }
        let grenze = Int(Double(anzahl) * 0.02)
        var gezaehlt = 0
        for (stufe, n) in stufen.enumerated() {
            gezaehlt += n
            if gezaehlt > grenze { return Double(stufe) / 20 }
        }
        return 21
    }
}

public enum BildAnalyse {
    /// At most this many cells along the longer side.
    static let zellen = 320

    private static let sperre = NSLock()
    nonisolated(unsafe) private static var zwischenspeicher: [Int: BildRaster] = [:]

    /// Grid of an image; `nil` if it cannot be read. Results are cached per image.
    public static func raster(_ daten: Data) -> BildRaster? {
        let schluessel = daten.count ^ daten.prefix(256).hashValue ^ daten.suffix(256).hashValue
        sperre.lock()
        if let bekannt = zwischenspeicher[schluessel] { sperre.unlock(); return bekannt }
        sperre.unlock()
        guard let quelle = CGImageSourceCreateWithData(daten as CFData, nil),
              let bild = CGImageSourceCreateThumbnailAtIndex(quelle, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: zellen,
              ] as CFDictionary) else { return nil }
        let (b, h) = (bild.width, bild.height)
        guard b > 0, h > 0, let ctx = CGContext(data: nil, width: b, height: h, bitsPerComponent: 8, bytesPerRow: b * 4,
                                               space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                               bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(bild, in: CGRect(x: 0, y: 0, width: b, height: h))
        guard let pixel = ctx.data?.bindMemory(to: UInt8.self, capacity: b * h * 4) else { return nil }
        var werte: [Double] = []
        werte.reserveCapacity(b * h)
        for i in 0..<(b * h) {
            werte.append(Farbe(rot: Int(pixel[i * 4]), gruen: Int(pixel[i * 4 + 1]), blau: Int(pixel[i * 4 + 2])).leuchtdichte)
        }
        let raster = BildRaster(breite: b, hoehe: h, leuchtdichten: werte)
        sperre.lock()
        if zwischenspeicher.count > 64 { zwischenspeicher.removeAll() }
        zwischenspeicher[schluessel] = raster
        sperre.unlock()
        return raster
    }
}

/// Text color on an unchanged background image (ADR 0029): the lighter or darker of the Theme's text and
/// background color, or automatically the one that does better on the image.
public enum BildTextfarbe: String, Codable, CaseIterable, Sendable {
    case automatisch = "auto", hell = "light", dunkel = "dark"

    public var name: String {
        let name = switch self {
        case .automatisch: "Automatisch"
        case .hell: "Hell"
        case .dunkel: "Dunkel"
        }
        return Lokalisierung.anzeige(name)
    }
}
