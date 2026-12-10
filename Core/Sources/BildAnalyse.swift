import CoreGraphics
import Foundation
import ImageIO

/// Luminances of an image (ADR 0029), downscaled to at most 320 px: fine enough that text or patterns in the image
/// do not blur into a medium gray. The worst 2 % of pixels count as noise.
public struct ImageGrid: Sendable {
    public let width: Int
    public let height: Int
    /// Relative luminance per WCAG for each cell, row by row from the top left.
    public let luminances: [Double]

    /// Share of the area in the region (fractions 0…1, y from the top) on which a color has at least this contrast.
    /// For images with light and dark zones this says more than the worst point.
    public func readableShare(_ color: RGBColor, from contrast: Double = 4.5, x0: Double, y0: Double, x1: Double, y1: Double) -> Double {
        let l = color.luminance
        let xs = max(0, Int((x0 * Double(width)).rounded(.down)))..<min(width, Int((x1 * Double(width)).rounded(.up)))
        let ys = max(0, Int((y0 * Double(height)).rounded(.down)))..<min(height, Int((y1 * Double(height)).rounded(.up)))
        var good = 0, all = 0
        for y in ys {
            for x in xs {
                let z = luminances[y * width + x]
                if (max(l, z) + 0.05) / (min(l, z) + 0.05) >= contrast { good += 1 }
                all += 1
            }
        }
        return all == 0 ? 0 : Double(good) / Double(all)
    }

    /// Worst contrast of a color against the image in the region (fractions 0…1, y from the top), excluding the worst
    /// 2 % of pixels (noise, isolated highlights).
    public func worstContrast(_ color: RGBColor, x0: Double, y0: Double, x1: Double, y1: Double) -> Double {
        let l = color.luminance
        let xs = max(0, Int((x0 * Double(width)).rounded(.down)))..<min(width, Int((x1 * Double(width)).rounded(.up)))
        let ys = max(0, Int((y0 * Double(height)).rounded(.down)))..<min(height, Int((y1 * Double(height)).rounded(.up)))
        // Count contrasts in steps of 0.05 instead of sorting: fast even for large regions.
        var steps = [Int](repeating: 0, count: 421)
        var count = 0
        for y in ys {
            for x in xs {
                let z = luminances[y * width + x]
                let k = (max(l, z) + 0.05) / (min(l, z) + 0.05)
                steps[min(420, Int(k * 20))] += 1
                count += 1
            }
        }
        guard count > 0 else { return 21 }
        let limit = Int(Double(count) * 0.02)
        var counted = 0
        for (step, n) in steps.enumerated() {
            counted += n
            if counted > limit { return Double(step) / 20 }
        }
        return 21
    }
}

public enum ImageAnalysis {
    /// At most this many cells along the longer side.
    static let cells = 320

    private static let lock = NSLock()
    nonisolated(unsafe) private static var cache: [Int: ImageGrid] = [:]

    /// Grid of an image; `nil` if it cannot be read. Results are cached per image.
    public static func grid(_ data: Data) -> ImageGrid? {
        let key = data.count ^ data.prefix(256).hashValue ^ data.suffix(256).hashValue
        lock.lock()
        if let known = cache[key] { lock.unlock(); return known }
        lock.unlock()
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: cells,
              ] as CFDictionary) else { return nil }
        let (b, h) = (image.width, image.height)
        guard b > 0, h > 0, let ctx = CGContext(data: nil, width: b, height: h, bitsPerComponent: 8, bytesPerRow: b * 4,
                                               space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                               bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: b, height: h))
        guard let pixel = ctx.data?.bindMemory(to: UInt8.self, capacity: b * h * 4) else { return nil }
        var values: [Double] = []
        values.reserveCapacity(b * h)
        for i in 0..<(b * h) {
            values.append(RGBColor(red: Int(pixel[i * 4]), green: Int(pixel[i * 4 + 1]), blue: Int(pixel[i * 4 + 2])).luminance)
        }
        let grid = ImageGrid(width: b, height: h, luminances: values)
        lock.lock()
        if cache.count > 64 { cache.removeAll() }
        cache[key] = grid
        lock.unlock()
        return grid
    }
}

/// Text color on an unchanged background image (ADR 0029): the lighter or darker of the Theme's text and
/// background color, or automatically the one that does better on the image.
public enum ImageTextColor: String, Codable, CaseIterable, Sendable {
    case automatically = "auto", light = "light", dark = "dark"

    public var name: String {
        let name = switch self {
        case .automatically: "Automatic"
        case .light: "Light"
        case .dark: "Dark"
        }
        return Localization.display(name)
    }
}
