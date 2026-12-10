import Foundation

extension Deck {
    /// File extensions that may be taken into the deck as a medium.
    public static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "gif", "webp", "svg"]
    public static let videoExtensions: Set<String> = ["mp4", "mov", "m4v"]
    public static let subtitleExtensions: Set<String> = ["vtt"]
    public static let mediaExtensions = imageExtensions.union(videoExtensions).union(subtitleExtensions)

    public static func isSupportedMedium(_ fileName: String) -> Bool {
        mediaExtensions.contains((fileName as NSString).pathExtension.lowercased())
    }

    /// Image, video or subtitle file (ADR 0014).
    public enum MediaKind: Sendable { case image, video, subtitle }

    public static func kind(ofMedium name: String) -> MediaKind {
        let ending = (name as NSString).pathExtension.lowercased()
        if videoExtensions.contains(ending) { return .video }
        if subtitleExtensions.contains(ending) { return .subtitle }
        return .image
    }

    /// Relative reference with which a slide points to a medium.
    public static func reference(onMedium name: String) -> String {
        "\(PackageNames.media)/\(name)"
    }

    /// Folder of the bundled fonts (ADR 0078) in preview and export.
    public static let fontsFolder = "fonts"

    /// Relative reference to an image of the Theme (ADR 0028), e.g. `theme-bilder/title-background.jpg`.
    public static func reference(onThemeImage option: String) -> String { "\(PackageNames.themeImages)/\(option).jpg" }

    /// Media for preview, presentation and PDF: those of the deck and the images of the Theme under their reference
    /// (medium names never contain „/“, so there is no overlap).
    public var mediaForDisplay: [String: Data] {
        var all = Fonts.all.merging(media) { _, deck in deck }
        for (option, data) in theme.images { all[Deck.reference(onThemeImage: option)] = data }
        return all
    }

    /// Takes a file into the deck as a medium.
    /// - Returns: the normalized name of the medium, unique in the deck.
    @discardableResult
    public mutating func addMediumAdd(fileName: String, data: Data) -> String {
        let name = freeMediaName(for: fileName)
        media[name] = data
        return name
    }

    /// Deletes a medium; a video takes its still image and its subtitles with it.
    public mutating func deleteMedium(_ name: String) {
        if let own = accessories.removeValue(forKey: name) {
            for part in [own.stillImage].compactMap({ $0 }) + own.subtitle { media[part] = nil }
        }
        for video in Array(accessories.keys) {
            var z = accessories[video]!
            if z.stillImage == name { z.stillImage = nil }
            z.subtitle.removeAll { $0 == name }
            accessories[video] = z.isEmpty ? nil : z
        }
        media[name] = nil
        textAlternatives[name] = nil
    }

    // MARK: Text alternative

    public func textAlternative(ofMedium name: String) -> TextAlternative {
        textAlternatives[name] ?? TextAlternative()
    }

    /// Sets the default for the `alt` of the medium. Slides that already contain it do not change.
    public mutating func setTextAlternative(_ textAlternative: TextAlternative, forMedium name: String) {
        textAlternatives[name] = textAlternative.isEmpty ? nil : textAlternative
    }

    /// `<img>` for the medium with its text alternative – for inserting into a slide.
    /// Without a text alternative `alt` is missing; the rule „Textalternativen“ then demands one.
    public func imageHTML(forMedium name: String) -> String {
        let src = SlidesScaffold.masked(Deck.reference(onMedium: name))
        let alternative = textAlternative(ofMedium: name)
        if alternative.decorative { return #"<img src="\#(src)" alt="">"# }
        let text = alternative.text.normalized
        // Without a text alternative no alt: alt="" would mean „decorative“; this way the rule „Textalternativen“ demands one.
        if text.isEmpty { return #"<img src="\#(src)">"# }
        return #"<img src="\#(src)" alt="\#(SlidesScaffold.masked(text))">"#
    }

    /// Background image of a slide – always decorative, regardless of the text alternative.
    public func backgroundHTML(forMedium name: String) -> String {
        Background.image(name).imageHTML!
    }

    // MARK: Replace

    /// Swaps the content of a medium for a new file. Name, text alternative and all references
    /// (including the background of a slide) remain. The extension of the new file must match the medium,
    /// because the name stays: an SVG under the name „logo.png“ would no longer be displayed.
    public mutating func replaceMedium(_ name: String, through data: Data, fileName: String) throws {
        guard media[name] != nil else { throw MediaError.mediumMissing(name) }
        func ending(_ file: String) -> String {
            let e = (file as NSString).pathExtension.lowercased()
            return e == "jpeg" ? "jpg" : e
        }
        guard Self.isSupportedMedium(fileName), ending(fileName) == ending(name) else { throw MediaError.otherKind }
        media[name] = data
    }

    // MARK: Rename

    /// Renames a medium; the extension stays, the name is normalized.
    /// References in slides are deliberately not adjusted – they then appear as Verweisfehler.
    /// - Returns: the new name.
    @discardableResult
    public mutating func renameMediumFor(_ name: String, in newName: String) throws -> String {
        let ending = (name as NSString).pathExtension
        var basis = newName.trimmingCharacters(in: .whitespaces)
        if Self.isSupportedMedium(basis) { basis = (basis as NSString).deletingPathExtension }
        let root = Self.unified(basis)
        guard !root.isEmpty else { throw MediaError.nameEmpty }
        let target = ending.isEmpty ? root : "\(root).\(ending)"
        guard target != name else { return name }
        guard media[target] == nil else { throw MediaError.nameAssigned(target) }
        media[target] = media.removeValue(forKey: name)
        textAlternatives[target] = textAlternatives.removeValue(forKey: name)
        // The assignment of still image and subtitles is preserved.
        accessories[target] = accessories.removeValue(forKey: name)
        for video in Array(accessories.keys) {
            var z = accessories[video]!
            if z.stillImage == name { z.stillImage = target }
            z.subtitle = z.subtitle.map { $0 == name ? target : $0 }
            accessories[video] = z
        }
        return target
    }

    /// The slides that reference the medium, in deck order.
    public func usages(ofMedium name: String) -> [Slide.ID] {
        slides.filter { slide in
            ReferenceCheck.references(in: slide).contains { ReferenceCheck.mediumName(from: $0) == name }
        }.map(\.id)
    }

    private func freeMediaName(`for` fileName: String) -> String {
        let ending = (fileName as NSString).pathExtension.lowercased()
        var basis = Self.unified((fileName as NSString).deletingPathExtension)
        if basis.isEmpty { basis = "medium" }
        func name(_ counter: Int) -> String {
            let root = counter == 1 ? basis : "\(basis)-\(counter)"
            return ending.isEmpty ? root : "\(root).\(ending)"
        }
        var counter = 1
        while media[name(counter)] != nil { counter += 1 }
        return name(counter)
    }

    /// Lowercase letters, umlauts spelled out, otherwise only a–z, 0–9 and hyphens.
    static func unified(_ text: String) -> String {
        let replaces = text.lowercased()
            .replacingOccurrences(of: "ä", with: "ae")
            .replacingOccurrences(of: "ö", with: "oe")
            .replacingOccurrences(of: "ü", with: "ue")
            .replacingOccurrences(of: "ß", with: "ss")
            .folding(options: .diacriticInsensitive, locale: nil)
        let parts = replaces.split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
        return parts.joined(separator: "-")
    }
}

/// The text alternative that a medium brings along when inserted.
public struct TextAlternative: Codable, Equatable, Sendable {
    public var text: String
    /// Purely decorative image: `alt=""` (implicitly role `presentation` per HTML).
    public var decorative: Bool

    public init(text: String = "", decorative: Bool = false) {
        self.text = text
        self.decorative = decorative
    }

    var isEmpty: Bool { !decorative && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

public enum MediaError: Error, Equatable, LocalizedError {
    case nameEmpty
    case nameAssigned(String)
    case mediumMissing(String)
    case otherKind

    public var errorDescription: String? {
        switch self {
        case .mediumMissing(let name): L("Ein Medium „\(name)“ gibt es im Deck nicht.")
        case .otherKind: L("Die neue Datei hat ein anderes Format als das Medium. Wähle eine Datei mit derselben Endung.")
        case .nameEmpty: L("Der Name braucht mindestens einen Buchstaben oder eine Ziffer.")
        case .nameAssigned(let name): L("Ein Medium „\(name)“ gibt es im Deck schon.")
        }
    }
}

// MARK: - Reference errors

/// A reference in a slide to a medium that does not exist in the deck.
/// Not a Befund: it violates no rule of the Regelwerk, but blocks agent changes just the same.
public struct ReferenceErrors: Equatable, Sendable {
    public let slideID: Slide.ID
    public let reference: String

    public init(slideID: Slide.ID, reference: String) {
        self.slideID = slideID
        self.reference = reference
    }

    public var message: String {
        L("„\(reference)“ gibt es im Deck nicht. Füge das Medium hinzu oder korrigiere den Verweis.")
    }
}

public enum ReferenceCheck {
    /// Attributes that refer to a file.
    private static let referenceAttribute: [(element: String, attribute: String)] = [
        ("img", "src"), ("source", "src"), ("image", "href"), ("use", "href"), ("object", "data"),
        ("video", "src"), ("video", "poster"), ("track", "src"),
    ]

    public static func check(_ deck: Deck) -> [ReferenceErrors] {
        deck.slides.flatMap { slide in
            references(in: slide)
                .filter { !exists($0, in: deck) }
                .map { ReferenceErrors(slideID: slide.id, reference: $0) }
        }
    }

    public static func check(_ slide: Slide, in deck: Deck) -> [ReferenceErrors] {
        check(Deck(language: deck.language, slides: [slide], media: deck.media))
    }

    /// All local (relative) references of a slide; external and embedded sources do not count.
    static func references(in slide: Slide) -> [String] {
        let background = slide.background?.imageSource.map { [$0] } ?? []
        return (background + HTMLFragment(slide.html).allElements.flatMap { element in
            referenceAttribute
                .filter { $0.element == element.name }
                .compactMap { element.attribute($0.attribute)?.trimmingCharacters(in: .whitespaces) }
        })
        .filter { !$0.isEmpty && !isExternal($0) }
    }

    private static func isExternal(_ reference: String) -> Bool {
        let lowercase = reference.lowercased()
        return ["http://", "https://", "data:", "//"].contains { lowercase.hasPrefix($0) } || lowercase.hasPrefix("#")
    }

    private static func exists(_ reference: String, in deck: Deck) -> Bool {
        mediumName(from: reference).map { deck.media[$0] != nil } ?? false
    }

    /// Name of the medium that a reference like `medien/logo.png` points to; `nil` outside the media folder.
    public static func mediumName(from reference: String) -> String? {
        let prefix = PackageNames.media + "/"
        guard reference.hasPrefix(prefix) else { return nil }
        let name = String(reference.dropFirst(prefix.count))
        let decoded = name.removingPercentEncoding ?? name
        return decoded.contains("/") || decoded.isEmpty ? nil : decoded
    }
}

// MARK: - Video (ADR 0014)

/// Information on the audio description of a video with sound (WCAG 1.2.5).
public enum AudioDescription: String, Sendable, CaseIterable {
    /// The picture shows nothing that one does not hear.
    case notNecessary = "not-needed"
    /// The description is contained in the sound.
    case inTone = "included"
}

/// What the „Video“ dialog asks for.
public struct VideoDetails: Equatable, Sendable {
    public var medium: String
    public var withTone: Bool
    public var subtitle: String?
    public var audioDescription: AudioDescription?
    public var description: String
    public var stillImage: String?

    public init(medium: String, withTone: Bool, subtitle: String?, audioDescription: AudioDescription?,
                description: String, stillImage: String?) {
        self.medium = medium
        self.withTone = withTone
        self.subtitle = subtitle
        self.audioDescription = audioDescription
        self.description = description
        self.stillImage = stillImage
    }
}

extension Deck {
    /// `<figure>` with `<video>`; subtitles labeled in the language of the deck.
    public func videoHTML(_ a: VideoDetails) -> String {
        func reference(_ name: String) -> String { SlidesScaffold.masked(Deck.reference(onMedium: name)) }
        var attribute = #"src="\#(reference(a.medium))" controls"#
        if !a.withTone { attribute += " muted" }
        if let stillImage = a.stillImage { attribute += #" poster="\#(reference(stillImage))""# }
        if a.withTone, let ad = a.audioDescription { attribute += #" data-audio-description="\#(ad.rawValue)""# }
        var lines = ["<figure>"]
        if a.withTone, let subtitle = a.subtitle {
            let code = String(language.prefix(2)).lowercased()
            let name = Locale(identifier: language).localizedString(forLanguageCode: code)
                .map { $0.prefix(1).uppercased() + $0.dropFirst() } ?? language
            lines.append("  <video \(attribute)>")
            lines.append(#"    <track kind="captions" src="\#(reference(subtitle))" srclang="\#(SlidesScaffold.masked(language))" label="\#(SlidesScaffold.masked(name))">"#)
            lines.append("  </video>")
        } else {
            lines.append("  <video \(attribute)></video>")
        }
        let description = a.description.normalized
        if !description.isEmpty { lines.append("  <figcaption>\(CodeBlock.masked(description))</figcaption>") }
        lines.append("</figure>")
        return lines.joined(separator: "\n")
    }
}

// MARK: - Accessories of a video

/// Still image and subtitle files that belong to a video. The files lie in `medien/` like all media;
/// in the media list they do not appear separately, only in the details of their video (ADR 0014).
public struct VideoAccessories: Codable, Equatable, Sendable {
    public var stillImage: String?
    public var subtitle: [String]

    public init(stillImage: String? = nil, subtitle: [String] = []) {
        self.stillImage = stillImage
        self.subtitle = subtitle
    }

    var isEmpty: Bool { stillImage == nil && subtitle.isEmpty }
}

extension Deck {
    public func accessories(ofVideo video: String) -> VideoAccessories {
        accessories[video] ?? VideoAccessories()
    }

    /// Does the medium belong to a video as still image or subtitles?
    public func isAccessories(_ name: String) -> Bool {
        accessories.values.contains { $0.stillImage == name || $0.subtitle.contains(name) }
    }

    /// The media of the media list: everything except the accessories of videos.
    public var mainMedia: [String] {
        media.keys.filter { !isAccessories($0) }.sorted()
    }

    /// Sets or replaces the still image of a video.
    @discardableResult
    public mutating func addStillImageAdd(_ data: Data, toVideo video: String) -> String {
        if let alt = accessories[video]?.stillImage { media[alt] = nil }
        let name = addMediumAdd(fileName: Deck.stillImageName(forVideo: video), data: data)
        accessories[video, default: VideoAccessories()].stillImage = name
        return name
    }

    @discardableResult
    public mutating func addSubtitleAdd(fileName: String, data: Data, toVideo video: String) -> String {
        let name = addMediumAdd(fileName: fileName, data: data)
        accessories[video, default: VideoAccessories()].subtitle.append(name)
        return name
    }

    public mutating func removeSubtitle(_ name: String, ofVideo video: String) {
        accessories[video]?.subtitle.removeAll { $0 == name }
        if accessories[video]?.isEmpty == true { accessories[video] = nil }
        media[name] = nil
    }

    /// The video to which a loosely added subtitle file belongs by name:
    /// `demo.vtt` or `demo.de.vtt` for `demo.mp4`.
    public func videoForSubtitle(_ fileName: String) -> String? {
        var root = (fileName as NSString).deletingPathExtension
        let videos = media.keys.filter { Deck.kind(ofMedium: $0) == .video }
        func matching(_ s: String) -> String? {
            let unified = Deck.unified(s)
            return videos.sorted().first { Deck.unified(($0 as NSString).deletingPathExtension) == unified }
        }
        if let video = matching(root) { return video }
        root = (root as NSString).deletingPathExtension
        return matching(root)
    }
}

extension Data {
    /// Cheap fingerprint for preview caches: size plus start and end of the data.
    /// Detects a replaced medium even at equal size, without reading large videos entirely.
    public var metric: String {
        var hasher = Hasher()
        hasher.combine(prefix(4096))
        hasher.combine(suffix(4096))
        return "\(count)-\(hasher.finalize())"
    }
}
