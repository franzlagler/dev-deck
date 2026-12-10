import Foundation

/// A presentation: ordered slides with a language and their media.
public struct Deck: Equatable, Sendable {
    public var sprache: String
    public var slides: [Slide]
    /// Media of the deck, by file name.
    public var medien: [String: Data]
    /// Copy of the Theme with which the deck is displayed.
    public var theme: Theme
    /// Text alternatives of the media by file name: default for the `alt` when inserting an image.
    public var textalternativen: [String: Textalternative]
    /// Still image and subtitles per video, by name of the video (ADR 0014).
    public var zubehoer: [String: VideoZubehoer]
    /// Title of the page in the HTML export: it becomes the `<h1>` above the slides (ADR 0035). Empty: title of the first slide.
    public var seitentitel: String

    public init(sprache: String, slides: [Slide], medien: [String: Data] = [:], theme: Theme = .standard,
                textalternativen: [String: Textalternative] = [:], zubehoer: [String: VideoZubehoer] = [:],
                seitentitel: String = "") {
        self.sprache = sprache
        self.slides = slides
        self.medien = medien
        self.theme = theme
        self.textalternativen = textalternativen
        self.zubehoer = zubehoer
        self.seitentitel = seitentitel
    }

    /// New deck: starts with a title slide from the Vorlage.
    public static func neu(sprache: String, theme: Theme = .standard) -> Deck {
        var deck = Deck(sprache: sprache, slides: [], theme: theme)
        let vorlage = Vorlage.titelfolie
        deck.slides = [Slide(id: "titel", html: vorlage.html(in: deck), folienart: vorlage.folienart)]
        return deck
    }
}

// MARK: - Package format

public enum DeckPackageFehler: Error, Equatable {
    case keinOrdner
    case manifestFehlt
    case manifestUngueltig
    case slideFehlt(String)
    case themeUngueltig
}

private struct Manifest: Codable {
    var sprache: String
    var slides: [String]
    var textalternativen: [String: Textalternative]?
    var zubehoer: [String: VideoZubehoer]?
    var seitentitel: String?
    /// Folienart per slide, only if it is not the default.
    var folienarten: [String: Folienart]?
    /// Fade image and text color on image per slide, only where the slide deviates from the Theme (ADR 0029).
    var bildAbschwaechen: [String: Bool]?
    var bildTextfarben: [String: BildTextfarbe]?
    /// Overrides of the styling per slide, only where the slide deviates from the Theme (ADR 0054).
    var gestaltung: [String: [String: String]]?
}

enum PackageNamen {
    static let manifest = "manifest.json"
    static let slides = "slides"
    static let medien = "medien"
    static let theme = "theme.json"
    /// Images of the Theme (ADR 0028), per area `<option>.jpg`.
    static let themeBilder = "theme-bilder"
    static func slideDatei(_ id: String) -> String { "\(id).html" }
    static func notizenDatei(_ id: String) -> String { "\(id).notizen.md" }
    static func hintergrundDatei(_ id: String) -> String { "\(id).hintergrund.json" }
}

extension Deck {
    /// Reads a deck from a `.devdeck` package.
    public init(package: FileWrapper) throws {
        guard package.isDirectory, let children = package.fileWrappers else {
            throw DeckPackageFehler.keinOrdner
        }
        guard let manifestDaten = children[PackageNamen.manifest]?.regularFileContents else {
            throw DeckPackageFehler.manifestFehlt
        }
        guard let manifest = try? JSONDecoder().decode(Manifest.self, from: manifestDaten) else {
            throw DeckPackageFehler.manifestUngueltig
        }
        let slideDateien = children[PackageNamen.slides]?.fileWrappers ?? [:]
        let slides = try manifest.slides.map { id in
            guard let daten = slideDateien[PackageNamen.slideDatei(id)]?.regularFileContents else {
                throw DeckPackageFehler.slideFehlt(id)
            }
            let notizen = slideDateien[PackageNamen.notizenDatei(id)]?.regularFileContents
                .map { String(decoding: $0, as: UTF8.self) } ?? ""
            // Older decks had the background image in the HTML; it becomes a property of the slide (ADR 0012).
            let (ohneBild, altesBild) = Hintergrund.uebernimm(aus: Ueberschriften.uebernimm(Klassen.migriert(String(decoding: daten, as: UTF8.self))))
            // Older decks had the Vorlage as an outer wrapper in the HTML; it becomes the Folienart (ADR 0016).
            let (html, alteArt) = Folienart.uebernimm(aus: ohneBild)
            let hintergrund = slideDateien[PackageNamen.hintergrundDatei(id)]?.regularFileContents
                .flatMap { try? JSONDecoder().decode(Hintergrund.self, from: $0) } ?? altesBild
            return Slide(id: id, html: html, notizen: notizen, hintergrund: hintergrund,
                         folienart: manifest.folienarten?[id] ?? alteArt ?? .standard,
                         bildAbschwaechen: manifest.bildAbschwaechen?[id], bildTextfarbe: manifest.bildTextfarben?[id],
                         gestaltung: manifest.gestaltung?[id] ?? [:])
        }
        var medien: [String: Data] = [:]
        for (name, datei) in children[PackageNamen.medien]?.fileWrappers ?? [:] {
            if let daten = datei.regularFileContents { medien[name] = daten }
        }
        var theme = Theme.standard
        if let daten = children[PackageNamen.theme]?.regularFileContents {
            guard let gelesen = try? JSONDecoder().decode(Theme.self, from: daten) else {
                throw DeckPackageFehler.themeUngueltig
            }
            theme = gelesen
        }
        for (datei, wrapper) in children[PackageNamen.themeBilder]?.fileWrappers ?? [:] where datei.hasSuffix(".jpg") {
            if let daten = wrapper.regularFileContents { theme.bilder[String(datei.dropLast(4))] = daten }
        }
        self.init(sprache: manifest.sprache, slides: slides, medien: medien, theme: theme,
                  textalternativen: manifest.textalternativen ?? [:], zubehoer: manifest.zubehoer ?? [:],
                  seitentitel: manifest.seitentitel ?? "")
    }

    private static func nurGesetzte<T>(_ paare: [(String, T?)]) -> [String: T]? {
        let gesetzt = Dictionary(uniqueKeysWithValues: paare.compactMap { id, wert in wert.map { (id, $0) } })
        return gesetzt.isEmpty ? nil : gesetzt
    }

    private static func folienarten(_ slides: [Slide]) -> [String: Folienart]? {
        let arten = Dictionary(uniqueKeysWithValues: slides.filter { $0.folienart != .standard }.map { ($0.id, $0.folienart) })
        return arten.isEmpty ? nil : arten
    }

    /// Writes the deck as a `.devdeck` package.
    public func package() throws -> FileWrapper {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let manifest = try encoder.encode(Manifest(sprache: sprache, slides: slides.map(\.id),
                                                   textalternativen: textalternativen.isEmpty ? nil : textalternativen,
                                                   zubehoer: zubehoer.isEmpty ? nil : zubehoer,
                                                   seitentitel: seitentitel.isEmpty ? nil : seitentitel,
                                                   folienarten: Self.folienarten(slides),
                                                   bildAbschwaechen: Self.nurGesetzte(slides.map { ($0.id, $0.bildAbschwaechen) }),
                                                   bildTextfarben: Self.nurGesetzte(slides.map { ($0.id, $0.bildTextfarbe) }),
                                                   gestaltung: Self.nurGesetzte(slides.map { ($0.id, $0.gestaltung.isEmpty ? nil : $0.gestaltung) })))

        var slideDateien: [String: FileWrapper] = [:]
        for slide in slides {
            slideDateien[PackageNamen.slideDatei(slide.id)] =
                FileWrapper(regularFileWithContents: Data(slide.html.utf8))
            if !slide.notizen.isEmpty {
                slideDateien[PackageNamen.notizenDatei(slide.id)] =
                    FileWrapper(regularFileWithContents: Data(slide.notizen.utf8))
            }
            if let hintergrund = slide.hintergrund {
                slideDateien[PackageNamen.hintergrundDatei(slide.id)] =
                    FileWrapper(regularFileWithContents: try encoder.encode(hintergrund))
            }
        }
        var inhalt: [String: FileWrapper] = [
            PackageNamen.manifest: FileWrapper(regularFileWithContents: manifest),
            PackageNamen.slides: FileWrapper(directoryWithFileWrappers: slideDateien),
        ]
        inhalt[PackageNamen.theme] = FileWrapper(regularFileWithContents: try encoder.encode(theme))
        if !theme.bilder.isEmpty {
            inhalt[PackageNamen.themeBilder] = FileWrapper(directoryWithFileWrappers: Dictionary(uniqueKeysWithValues:
                theme.bilder.map { ("\($0.key).jpg", FileWrapper(regularFileWithContents: $0.value)) }))
        }
        if !medien.isEmpty {
            inhalt[PackageNamen.medien] = FileWrapper(
                directoryWithFileWrappers: medien.mapValues { FileWrapper(regularFileWithContents: $0) })
        }
        return FileWrapper(directoryWithFileWrappers: inhalt)
    }
}
