import AVFoundation
import AppKit
import DevDeckCore

/// Erzeugt das Standbild eines Videos: das erste Bild als JPEG (ADR 0014).
enum Standbild {
    static func erzeuge(aus daten: Data, endung: String) async -> Data? {
        let datei = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).\(endung)")
        do { try daten.write(to: datei) } catch { return nil }
        defer { try? FileManager.default.removeItem(at: datei) }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: datei))
        generator.appliesPreferredTrackTransform = true
        guard let (bild, _) = try? await generator.image(at: .zero) else { return nil }
        return NSBitmapImageRep(cgImage: bild).representation(using: .jpeg, properties: [.compressionFactor: 0.85])
    }

    /// Ein selbst gewähltes Bild als JPEG – so behält das Standbild seinen Namen und Folien ihren Verweis.
    static func jpeg(aus daten: Data) -> Data? {
        guard let bild = NSImage(data: daten),
              let cg = bild.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        return NSBitmapImageRep(cgImage: cg).representation(using: .jpeg, properties: [.compressionFactor: 0.85])
    }
}
