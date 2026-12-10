import AVFoundation
import AppKit
import DevDeckCore

/// Creates the still image of a video: the first frame as JPEG (ADR 0014).
enum StillImage {
    static func generate(from data: Data, ending: String) async -> Data? {
        let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).\(ending)")
        do { try data.write(to: file) } catch { return nil }
        defer { try? FileManager.default.removeItem(at: file) }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: file))
        generator.appliesPreferredTrackTransform = true
        guard let (image, _) = try? await generator.image(at: .zero) else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [.compressionFactor: 0.85])
    }

    /// A self-chosen image as JPEG – so the still image keeps its name and slides keep their reference.
    static func jpeg(from data: Data) -> Data? {
        guard let image = NSImage(data: data),
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        return NSBitmapImageRep(cgImage: cg).representation(using: .jpeg, properties: [.compressionFactor: 0.85])
    }
}
