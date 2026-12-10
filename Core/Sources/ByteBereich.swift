import Foundation
import UniformTypeIdentifiers

/// Auswertung von HTTP-`Range`-Anfragen für das Medien-Schema der App: WebKit lädt Videos stückweise (ADR 0014).
public enum ByteBereich {
    /// Bereich aus einem Kopf wie `bytes=0-1`, `bytes=90-` oder `bytes=-10`; `nil`, wenn er nicht erfüllbar ist.
    /// Mehrere Bereiche auf einmal unterstützt das Schema nicht.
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

    /// Wert für `Content-Range` einer Teilantwort.
    public static func contentRange(_ bereich: Range<Int>, gesamt: Int) -> String {
        "bytes \(bereich.lowerBound)-\(bereich.upperBound - 1)/\(gesamt)"
    }

    /// MIME-Typ eines Mediums; Untertitel-Dateien kennt das System nicht überall.
    public static func mimeTyp(fuer name: String) -> String {
        let endung = (name as NSString).pathExtension.lowercased()
        if endung == "vtt" { return "text/vtt" }
        return UTType(filenameExtension: endung)?.preferredMIMEType ?? "application/octet-stream"
    }
}

extension Deck {
    /// Name des Standbilds, das die App beim Hinzufügen eines Videos erzeugt.
    public static func standbildName(fuerVideo name: String) -> String {
        (name as NSString).deletingPathExtension + "-standbild.jpg"
    }
}
