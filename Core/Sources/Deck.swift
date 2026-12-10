import Foundation

/// A presentation: ordered slides with a language and their media.
public struct Deck: Equatable, Sendable {
    public var language: String
    public var slides: [Slide]
    /// Media of the deck, by file name.
    public var media: [String: Data]
    /// Copy of the Theme with which the deck is displayed.
    public var theme: Theme
    /// Text alternatives of the media by file name: default for the `alt` when inserting an image.
    public var textAlternatives: [String: TextAlternative]
    /// Still image and subtitles per video, by name of the video (ADR 0014).
    public var accessories: [String: VideoAccessories]
    /// Title of the page in the HTML export: it becomes the `<h1>` above the slides (ADR 0035). Empty: title of the first slide.
    public var pageTitle: String

    public init(language: String, slides: [Slide], media: [String: Data] = [:], theme: Theme = .standard,
                textAlternatives: [String: TextAlternative] = [:], accessories: [String: VideoAccessories] = [:],
                pageTitle: String = "") {
        self.language = language
        self.slides = slides
        self.media = media
        self.theme = theme
        self.textAlternatives = textAlternatives
        self.accessories = accessories
        self.pageTitle = pageTitle
    }

    /// New deck: starts with a title slide from the Vorlage.
    public static func new(language: String, theme: Theme = .standard) -> Deck {
        var deck = Deck(language: language, slides: [], theme: theme)
        let layout = SlideLayout.titleSlide
        deck.slides = [Slide(id: "title", html: layout.html(in: deck), slideType: layout.slideType)]
        return deck
    }
}

// MARK: - Package format

public enum DeckPackageError: Error, Equatable {
    case noFolder
    case manifestMissing
    case manifestInvalid
    case slideMissing(String)
    case themeInvalid
}

private struct Manifest: Codable {
    var language: String
    var slides: [String]
    var textAlternatives: [String: TextAlternative]?
    var accessories: [String: VideoAccessories]?
    var pageTitle: String?
    /// Folienart per slide, only if it is not the default.
    var slideTypes: [String: SlideType]?
    /// Fade image and text color on image per slide, only where the slide deviates from the Theme (ADR 0029).
    var imageFade: [String: Bool]?
    var imageTextColors: [String: ImageTextColor]?
    /// Overrides of the styling per slide, only where the slide deviates from the Theme (ADR 0054).
    var design: [String: [String: String]]?
}

enum PackageNames {
    static let manifest = "manifest.json"
    static let slides = "slides"
    static let media = "media"
    static let theme = "theme.json"
    /// Images of the Theme (ADR 0028), per area `<option>.jpg`.
    static let themeImages = "theme-images"
    static func slideFile(_ id: String) -> String { "\(id).html" }
    static func notesFile(_ id: String) -> String { "\(id).notes.md" }
    static func backgroundFile(_ id: String) -> String { "\(id).background.json" }
}

extension Deck {
    /// Reads a deck from a `.devdeck` package.
    public init(package: FileWrapper) throws {
        guard package.isDirectory, let children = package.fileWrappers else {
            throw DeckPackageError.noFolder
        }
        guard let manifestData = children[PackageNames.manifest]?.regularFileContents else {
            throw DeckPackageError.manifestMissing
        }
        guard let manifest = try? JSONDecoder().decode(Manifest.self, from: manifestData) else {
            throw DeckPackageError.manifestInvalid
        }
        let slideFiles = children[PackageNames.slides]?.fileWrappers ?? [:]
        let slides = try manifest.slides.map { id in
            guard let data = slideFiles[PackageNames.slideFile(id)]?.regularFileContents else {
                throw DeckPackageError.slideMissing(id)
            }
            let notes = slideFiles[PackageNames.notesFile(id)]?.regularFileContents
                .map { String(decoding: $0, as: UTF8.self) } ?? ""
            // Older decks had the background image in the HTML; it becomes a property of the slide (ADR 0012).
            let (withoutImage, oldImage) = Background.adopt(from: Headings.adopt(Classes.migrated(String(decoding: data, as: UTF8.self))))
            // Older decks had the Vorlage as an outer wrapper in the HTML; it becomes the Folienart (ADR 0016).
            let (html, oldKind) = SlideType.adopt(from: withoutImage)
            let background = slideFiles[PackageNames.backgroundFile(id)]?.regularFileContents
                .flatMap { try? JSONDecoder().decode(Background.self, from: $0) } ?? oldImage
            return Slide(id: id, html: html, notes: notes, background: background,
                         slideType: manifest.slideTypes?[id] ?? oldKind ?? .standard,
                         imageFade: manifest.imageFade?[id], imageTextColor: manifest.imageTextColors?[id],
                         design: manifest.design?[id] ?? [:])
        }
        var media: [String: Data] = [:]
        for (name, file) in children[PackageNames.media]?.fileWrappers ?? [:] {
            if let data = file.regularFileContents { media[name] = data }
        }
        var theme = Theme.standard
        if let data = children[PackageNames.theme]?.regularFileContents {
            guard let read = try? JSONDecoder().decode(Theme.self, from: data) else {
                throw DeckPackageError.themeInvalid
            }
            theme = read
        }
        for (file, wrapper) in children[PackageNames.themeImages]?.fileWrappers ?? [:] where file.hasSuffix(".jpg") {
            if let data = wrapper.regularFileContents { theme.images[String(file.dropLast(4))] = data }
        }
        self.init(language: manifest.language, slides: slides, media: media, theme: theme,
                  textAlternatives: manifest.textAlternatives ?? [:], accessories: manifest.accessories ?? [:],
                  pageTitle: manifest.pageTitle ?? "")
    }

    private static func onlySet<T>(_ pairs: [(String, T?)]) -> [String: T]? {
        let set = Dictionary(uniqueKeysWithValues: pairs.compactMap { id, value in value.map { (id, $0) } })
        return set.isEmpty ? nil : set
    }

    private static func slideTypes(_ slides: [Slide]) -> [String: SlideType]? {
        let kinds = Dictionary(uniqueKeysWithValues: slides.filter { $0.slideType != .standard }.map { ($0.id, $0.slideType) })
        return kinds.isEmpty ? nil : kinds
    }

    /// Writes the deck as a `.devdeck` package.
    public func package() throws -> FileWrapper {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let manifest = try encoder.encode(Manifest(language: language, slides: slides.map(\.id),
                                                   textAlternatives: textAlternatives.isEmpty ? nil : textAlternatives,
                                                   accessories: accessories.isEmpty ? nil : accessories,
                                                   pageTitle: pageTitle.isEmpty ? nil : pageTitle,
                                                   slideTypes: Self.slideTypes(slides),
                                                   imageFade: Self.onlySet(slides.map { ($0.id, $0.imageFade) }),
                                                   imageTextColors: Self.onlySet(slides.map { ($0.id, $0.imageTextColor) }),
                                                   design: Self.onlySet(slides.map { ($0.id, $0.design.isEmpty ? nil : $0.design) })))

        var slideFiles: [String: FileWrapper] = [:]
        for slide in slides {
            slideFiles[PackageNames.slideFile(slide.id)] =
                FileWrapper(regularFileWithContents: Data(slide.html.utf8))
            if !slide.notes.isEmpty {
                slideFiles[PackageNames.notesFile(slide.id)] =
                    FileWrapper(regularFileWithContents: Data(slide.notes.utf8))
            }
            if let background = slide.background {
                slideFiles[PackageNames.backgroundFile(slide.id)] =
                    FileWrapper(regularFileWithContents: try encoder.encode(background))
            }
        }
        var content: [String: FileWrapper] = [
            PackageNames.manifest: FileWrapper(regularFileWithContents: manifest),
            PackageNames.slides: FileWrapper(directoryWithFileWrappers: slideFiles),
        ]
        content[PackageNames.theme] = FileWrapper(regularFileWithContents: try encoder.encode(theme))
        if !theme.images.isEmpty {
            content[PackageNames.themeImages] = FileWrapper(directoryWithFileWrappers: Dictionary(uniqueKeysWithValues:
                theme.images.map { ("\($0.key).jpg", FileWrapper(regularFileWithContents: $0.value)) }))
        }
        if !media.isEmpty {
            content[PackageNames.media] = FileWrapper(
                directoryWithFileWrappers: media.mapValues { FileWrapper(regularFileWithContents: $0) })
        }
        return FileWrapper(directoryWithFileWrappers: content)
    }
}
