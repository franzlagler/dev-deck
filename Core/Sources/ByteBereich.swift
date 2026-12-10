import Foundation
import UniformTypeIdentifiers

/// Evaluation of HTTP `Range` requests for the app's media scheme: WebKit loads videos piece by piece (ADR 0014).
public enum ByteBereich {
    /// Range from a header like `bytes=0-1`, `bytes=90-` or `bytes=-10`; `nil` if it cannot be satisfied.
    /// The scheme does not support several ranges at once.
    public static func lies(_ kopf: String, gesamt: Int) -> Range<Int>? {
        guard gesamt > 0, kopf.hasPrefix("bytes="), !kopf.contains(",") else { return nil }
        let teile = kopf.dropFirst(6).split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        guard teile.count == 2 else { return nil }
        let (anfang, ende) = (Int(teile[0].trimmingCharacters(in: .whitespaces)), Int(teile[1].trimmingCharacters(in: .whitespaces)))
        switch (anfang, ende) {
        case let (a?, e?):
            guard a <= e, a < gesamt else { return nil }
            return a..<min(e + 1, gesamt)
        case let (a?, nil):
            guard a < gesamt, teile[1].isEmpty else { return nil }
            return a..<gesamt
        case let (nil, n?):
            guard teile[0].isEmpty, n > 0 else { return nil }
            return max(0, gesamt - n)..<gesamt
        default:
            return nil
        }
    }

    /// Value for `Content-Range` of a partial response.
    public static func contentRange(_ bereich: Range<Int>, gesamt: Int) -> String {
        "bytes \(bereich.lowerBound)-\(bereich.upperBound - 1)/\(gesamt)"
    }

    /// MIME type of a medium; the system does not know subtitle files everywhere.
    public static func mimeTyp(fuer name: String) -> String {
        let endung = (name as NSString).pathExtension.lowercased()
        if endung == "vtt" { return "text/vtt" }
        return UTType(filenameExtension: endung)?.preferredMIMEType ?? "application/octet-stream"
    }
}

extension Deck {
    /// Name of the still image the app creates when adding a video.
    public static func standbildName(fuerVideo name: String) -> String {
        (name as NSString).deletingPathExtension + "-standbild.jpg"
    }
}
