import AppKit
import DevDeckCore
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// Images of the Theme (ADR 0028): scaled down when added and saved as JPEG so that the library and
/// every deck with this Theme stay small.
enum ThemeImageProcessing {
    /// At most 2560 px on the longer side, JPEG with quality 0.82. `nil` if the file is not an image.
    static func jpeg(from url: URL, maxPixel: Int = 2560, quality: Double = 0.82) -> Data? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let target = NSMutableData()
        guard let writer = CGImageDestinationCreateWithData(target, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(writer, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(writer) else { return nil }
        return target as Data
    }
}

/// Image of an area in the Theme editor: preview image, "Choose Image …" or "Replace …" and "Remove".
/// Slides with "As in the Theme" show it; a slide can choose its own in the inspector.
struct ThemeImageChoice: View {
    @Binding var theme: Theme
    let option: String
    /// Identifier of the area, e.g. "title slide".
    let range: String

    private var name: String { DesignSchema.rangeName(range) }
    private var image: NSImage? { theme.images[option].flatMap(NSImage.init(data:)) }
    /// Prefix of the image settings, e.g. `title` for `title-background` (ADR 0029).
    private var prefix: String { String(option.prefix { $0 != "-" }) }
    private var faded: Bool { theme.design("\(prefix)-image-soften") != "off" }

    var body: some View {
        imageLine
        Toggle("Soften image", isOn: Binding(get: { faded },
                                                 set: { theme.designValues["\(prefix)-image-soften"] = $0 ? "on" : "off" }))
            .help("A scrim in the background color – calculated so text stays readable on any image.")
        if !faded {
            // The note sits in the row of its toggle, without a divider in between.
            VStack(alignment: .leading, spacing: 12) {
                Picker("Text color on image", selection: Binding(get: { theme.design("\(prefix)-image-color") },
                                                                set: { theme.designValues["\(prefix)-image-color"] = $0 })) {
                    ForEach(ImageTextColor.allCases, id: \.self) { Text($0.name).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
                check
            }
        }
    }

    /// Result of the rule "Text on image" for the sample slide of this area with the Theme's image.
    @ViewBuilder private var check: some View {
        if theme.images[option] == nil {
            Hint("Without softening, you check readability on each slide yourself.")
        } else {
            let slide = DesignSchema.sampleSlide(for: range)
            let findings = Rules.standard.check(Deck(language: "de", slides: [slide], theme: theme)).filter { $0.rule == .textOnImage }
            if let finding = findings.first {
                Label(finding.message, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Label("Check for yourself that the text on the image is easy to read.", systemImage: "circle.lefthalf.striped.horizontal").foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Preview with "Ersetzen" and "Entfernen" is left-aligned, not in one row with a label (which would push it to the right).
    private var imageLine: some View {
        HStack(alignment: .center, spacing: 12) {
            Group {
                if let image {
                    Image(nsImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "photo").font(.title2).foregroundStyle(.tertiary).accessibilityHidden(true)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.quaternary.opacity(0.5))
                }
            }
            .frame(width: 96, height: 54)
            .clipShape(.rect(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator))
            .accessibilityLabel(image == nil ? String(localized: "No image in the theme") : String(localized: "Theme image for \(name)"))
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Button(image == nil ? "Choose Image …" : "Replace …", action: select)
                    if image != nil {
                        Button("Remove", role: .destructive) { theme.images[option] = nil }
                    }
                }
                Text(image == nil
                     ? "Without an image, each slide picks its own; until then a placeholder."
                     : "Slides set to “As in theme” show this image; a slide can pick its own.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func select() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.message = String(localized: "Choose background image for “\(name)”")
        guard panel.runModal() == .OK, let url = panel.url,
              let data = ThemeImageProcessing.jpeg(from: url) else { return }
        theme.images[option] = data
        AccessibilityNotification.Announcement(String(localized: "Image for \(name) applied")).post()
    }
}

/// Storage of the Theme images next to `themes.json`: one folder per Theme with `<option>.jpg`.
enum ThemeImageStorage {
    nonisolated static var folder: URL {
        ThemeLibraryStorage.fileURL.deletingLastPathComponent().appending(path: "theme-images", directoryHint: .isDirectory)
    }

    nonisolated static func read(_ identifier: String) -> [String: Data] {
        let path = folder.appending(path: identifier, directoryHint: .isDirectory)
        guard let files = try? FileManager.default.contentsOfDirectory(at: path, includingPropertiesForKeys: nil) else { return [:] }
        var images: [String: Data] = [:]
        for file in files where file.pathExtension == "jpg" {
            images[file.deletingPathExtension().lastPathComponent] = try? Data(contentsOf: file)
        }
        return images
    }

    /// Writes the images of all custom Themes and removes folders of deleted Themes or Themes without images.
    static func write(_ themes: [Theme]) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let withImages = themes.filter { !$0.images.isEmpty }
        for alt in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        where !withImages.contains(where: { $0.identifier == alt.lastPathComponent }) {
            try? fm.removeItem(at: alt)
        }
        for theme in withImages {
            let path = folder.appending(path: theme.identifier, directoryHint: .isDirectory)
            try? fm.removeItem(at: path)
            try fm.createDirectory(at: path, withIntermediateDirectories: true)
            for (option, data) in theme.images {
                try data.write(to: path.appending(path: "\(option).jpg"), options: .atomic)
            }
        }
    }
}
