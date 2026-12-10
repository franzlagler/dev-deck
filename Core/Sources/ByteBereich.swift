import Foundation
import UniformTypeIdentifiers

/// Evaluation of HTTP `Range` requests for the app's media scheme: WebKit loads videos piece by piece (ADR 0014).
public enum ByteRange {
    /// Range from a header like `bytes=0-1`, `bytes=90-` or `bytes=-10`; `nil` if it cannot be satisfied.
    /// The scheme does not support several ranges at once.
    public static func read(_ header: String, total: Int) -> Range<Int>? {
        guard total > 0, header.hasPrefix("bytes="), !header.contains(",") else { return nil }
        let parts = header.dropFirst(6).split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        let (start, end) = (Int(parts[0].trimmingCharacters(in: .whitespaces)), Int(parts[1].trimmingCharacters(in: .whitespaces)))
        switch (start, end) {
        case let (a?, e?):
            guard a <= e, a < total else { return nil }
            return a..<min(e + 1, total)
        case let (a?, nil):
            guard a < total, parts[1].isEmpty else { return nil }
            return a..<total
        case let (nil, n?):
            guard parts[0].isEmpty, n > 0 else { return nil }
            return max(0, total - n)..<total
        default:
            return nil
        }
    }

    /// Value for `Content-Range` of a partial response.
    public static func contentRange(_ range: Range<Int>, total: Int) -> String {
        "bytes \(range.lowerBound)-\(range.upperBound - 1)/\(total)"
    }

    /// MIME type of a medium; the system does not know subtitle files everywhere.
    public static func mimeType(`for` name: String) -> String {
        let ending = (name as NSString).pathExtension.lowercased()
        if ending == "vtt" { return "text/vtt" }
        return UTType(filenameExtension: ending)?.preferredMIMEType ?? "application/octet-stream"
    }
}

extension Deck {
    /// Name of the still image the app creates when adding a video.
    public static func stillImageName(forVideo name: String) -> String {
        (name as NSString).deletingPathExtension + "-standbild.jpg"
    }
}
