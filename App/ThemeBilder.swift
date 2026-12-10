import AppKit
import DevDeckCore
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// Images of the Theme (ADR 0028): scaled down when added and saved as JPEG so that the library and
/// every deck with this Theme stay small.
enum ThemeBildAufbereitung {
    /// At most 2560 px on the longer side, JPEG with quality 0.82. `nil` if the file is not an image.
    static func jpeg(aus url: URL, maxPixel: Int = 2560, qualitaet: Double = 0.82) -> Data? {
        guard let quelle = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let optionen: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let bild = CGImageSourceCreateThumbnailAtIndex(quelle, 0, optionen as CFDictionary) else { return nil }
        let ziel = NSMutableData()
        guard let schreiber = CGImageDestinationCreateWithData(ziel, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(schreiber, bild, [kCGImageDestinationLossyCompressionQuality: qualitaet] as CFDictionary)
        guard CGImageDestinationFinalize(schreiber) else { return nil }
        return ziel as Data
    }
}

/// Image of an area in the Theme editor: preview image, "Bild wählen …" or "Ersetzen …" and "Entfernen".
/// Slides with "Wie im Theme" show it; a slide can choose its own in the inspector.
struct ThemeBildWahl: View {
    @Binding var theme: Theme
    let option: String
    /// Identifier of the area, e.g. "Titelfolie".
    let bereich: String

    private var name: String { GestaltungsSchema.bereichName(bereich) }
    private var bild: NSImage? { theme.bilder[option].flatMap(NSImage.init(data:)) }
    /// Prefix of the image settings, e.g. `title` for `title-background` (ADR 0029).
    private var praefix: String { String(option.prefix { $0 != "-" }) }
    private var abgeschwaecht: Bool { theme.gestaltung("\(praefix)-image-soften") != "off" }

    var body: some View {
        bildZeile
        Toggle("Bild abschwächen", isOn: Binding(get: { abgeschwaecht },
                                                 set: { theme.gestaltungswerte["\(praefix)-image-soften"] = $0 ? "on" : "off" }))
            .help("Ein Schleier in der Hintergrundfarbe – berechnet so, dass Text auf jedem Bild lesbar bleibt.")
        if !abgeschwaecht {
            // The note sits in the row of its toggle, without a divider in between.
            VStack(alignment: .leading, spacing: 12) {
                Picker("Textfarbe auf Bild", selection: Binding(get: { theme.gestaltung("\(praefix)-image-color") },
                                                                set: { theme.gestaltungswerte["\(praefix)-image-color"] = $0 })) {
                    ForEach(BildTextfarbe.allCases, id: \.self) { Text($0.name).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
                pruefung
            }
        }
    }

    /// Result of the rule "Text auf Bild" for the sample slide of this area with the Theme's image.
    @ViewBuilder private var pruefung: some View {
        if theme.bilder[option] == nil {
            Hinweis("Ohne Abschwächen prüfst du die Lesbarkeit auf jeder Folie selbst.")
        } else {
            let folie = GestaltungsSchema.musterfolie(fuer: bereich)
            let befunde = Regelwerk.standard.pruefe(Deck(sprache: "de", slides: [folie], theme: theme)).filter { $0.regel == .textAufBild }
            if let befund = befunde.first {
                Label(befund.meldung, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Label("Prüfe selbst, ob der Text auf dem Bild gut lesbar ist.", systemImage: "circle.lefthalf.striped.horizontal").foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Preview with "Ersetzen" and "Entfernen" is left-aligned, not in one row with a label (which would push it to the right).
    private var bildZeile: some View {
        HStack(alignment: .center, spacing: 12) {
            Group {
                if let bild {
                    Image(nsImage: bild).resizable().scaledToFill()
                } else {
                    Image(systemName: "photo").font(.title2).foregroundStyle(.tertiary).accessibilityHidden(true)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.quaternary.opacity(0.5))
                }
            }
            .frame(width: 96, height: 54)
            .clipShape(.rect(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator))
            .accessibilityLabel(bild == nil ? String(localized: "Kein Bild im Theme") : String(localized: "Bild des Themes für \(name)"))
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Button(bild == nil ? "Bild wählen …" : "Ersetzen …", action: waehle)
                    if bild != nil {
                        Button("Entfernen", role: .destructive) { theme.bilder[option] = nil }
                    }
                }
                Text(bild == nil
                     ? "Ohne Bild wählt jede Folie ihr eigenes; bis dahin ein Platzhalter."
                     : "Folien mit „Wie im Theme“ zeigen dieses Bild; eine Folie kann ein eigenes wählen.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func waehle() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.message = String(localized: "Hintergrundbild für „\(name)“ wählen")
        guard panel.runModal() == .OK, let url = panel.url,
              let daten = ThemeBildAufbereitung.jpeg(aus: url) else { return }
        theme.bilder[option] = daten
        AccessibilityNotification.Announcement(String(localized: "Bild für \(name) übernommen")).post()
    }
}

/// Storage of the Theme images next to `themes.json`: one folder per Theme with `<option>.jpg`.
enum ThemeBildSpeicher {
    nonisolated static var ordner: URL {
        ThemeBibliothekSpeicher.dateiURL.deletingLastPathComponent().appending(path: "theme-bilder", directoryHint: .isDirectory)
    }

    nonisolated static func lies(_ kennung: String) -> [String: Data] {
        let pfad = ordner.appending(path: kennung, directoryHint: .isDirectory)
        guard let dateien = try? FileManager.default.contentsOfDirectory(at: pfad, includingPropertiesForKeys: nil) else { return [:] }
        var bilder: [String: Data] = [:]
        for datei in dateien where datei.pathExtension == "jpg" {
            bilder[datei.deletingPathExtension().lastPathComponent] = try? Data(contentsOf: datei)
        }
        return bilder
    }

    /// Writes the images of all custom Themes and removes folders of deleted Themes or Themes without images.
    static func schreibe(_ themes: [Theme]) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: ordner, withIntermediateDirectories: true)
        let mitBildern = themes.filter { !$0.bilder.isEmpty }
        for alt in (try? fm.contentsOfDirectory(at: ordner, includingPropertiesForKeys: nil)) ?? []
        where !mitBildern.contains(where: { $0.kennung == alt.lastPathComponent }) {
            try? fm.removeItem(at: alt)
        }
        for theme in mitBildern {
            let pfad = ordner.appending(path: theme.kennung, directoryHint: .isDirectory)
            try? fm.removeItem(at: pfad)
            try fm.createDirectory(at: pfad, withIntermediateDirectories: true)
            for (option, daten) in theme.bilder {
                try daten.write(to: pfad.appending(path: "\(option).jpg"), options: .atomic)
            }
        }
    }
}
