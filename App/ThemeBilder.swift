import AppKit
import DevDeckCore
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// Bilder des Themes (ADR 0028): beim Hinzufügen verkleinert und als JPEG gespeichert, damit Bibliothek und
/// jedes Deck mit diesem Theme klein bleiben.
enum ThemeBildAufbereitung {
    /// Höchstens 2560 px an der längeren Seite, JPEG mit Qualität 0,82. `nil`, wenn die Datei kein Bild ist.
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

/// Bild eines Bereichs im Theme-Editor: Vorschaubild, „Bild wählen …“ bzw. „Ersetzen …“ und „Entfernen“.
/// Folien mit „Wie im Theme“ zeigen es; eine Folie kann im Inspektor ein eigenes wählen.
struct ThemeBildWahl: View {
    @Binding var theme: Theme
    let option: String
    /// Kennung des Bereichs, z. B. „Titelfolie“.
    let bereich: String

    private var name: String { GestaltungsSchema.bereichName(bereich) }
    private var bild: NSImage? { theme.bilder[option].flatMap(NSImage.init(data:)) }
    /// Präfix der Bild-Einstellungen, z. B. `title` für `title-background` (ADR 0029).
    private var praefix: String { String(option.prefix { $0 != "-" }) }
    private var abgeschwaecht: Bool { theme.gestaltung("\(praefix)-image-soften") != "off" }

    var body: some View {
        bildZeile
        Toggle("Bild abschwächen", isOn: Binding(get: { abgeschwaecht },
                                                 set: { theme.gestaltungswerte["\(praefix)-image-soften"] = $0 ? "on" : "off" }))
            .help("Ein Schleier in der Hintergrundfarbe – berechnet so, dass Text auf jedem Bild lesbar bleibt.")
        if !abgeschwaecht {
            // Der Hinweis steht in der Zeile seines Umschalters, ohne Trennlinie dazwischen.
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

    /// Ergebnis von Regel „Text auf Bild“ für die Musterfolie dieses Bereichs mit dem Bild des Themes.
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

    /// Vorschau mit „Ersetzen“ und „Entfernen“ steht links bündig, nicht in einer Zeile mit Beschriftung (die schöbe sie nach rechts).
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

/// Speicher der Theme-Bilder neben `themes.json`: je Theme ein Ordner mit `<option>.jpg`.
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

    /// Schreibt die Bilder aller eigenen Themes und entfernt Ordner gelöschter oder bildloser Themes.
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
