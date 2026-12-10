import Foundation

extension Deck {
    /// Dateiendungen, die als Medium ins Deck übernommen werden dürfen.
    public static let bildEndungen: Set<String> = ["png", "jpg", "jpeg", "gif", "webp", "svg"]
    public static let videoEndungen: Set<String> = ["mp4", "mov", "m4v"]
    public static let untertitelEndungen: Set<String> = ["vtt"]
    public static let medienEndungen = bildEndungen.union(videoEndungen).union(untertitelEndungen)

    public static func istUnterstuetztesMedium(_ dateiname: String) -> Bool {
        medienEndungen.contains((dateiname as NSString).pathExtension.lowercased())
    }

    /// Bild, Video oder Untertitel-Datei (ADR 0014).
    public enum MedienArt: Sendable { case bild, video, untertitel }

    public static func art(vonMedium name: String) -> MedienArt {
        let endung = (name as NSString).pathExtension.lowercased()
        if videoEndungen.contains(endung) { return .video }
        if untertitelEndungen.contains(endung) { return .untertitel }
        return .bild
    }

    /// Relativer Verweis, mit dem eine Slide auf ein Medium zeigt.
    public static func verweis(aufMedium name: String) -> String {
        "\(PackageNamen.medien)/\(name)"
    }

    /// Ordner der mitgelieferten Schriften (ADR 0078) in Vorschau und Export.
    public static let schriftenOrdner = "schriften"

    /// Relativer Verweis auf ein Bild des Themes (ADR 0028), z. B. `theme-bilder/title-background.jpg`.
    public static func verweis(aufThemeBild option: String) -> String { "\(PackageNamen.themeBilder)/\(option).jpg" }

    /// Medien für Vorschau, Präsentation und PDF: die des Decks und die Bilder des Themes unter ihrem Verweis
    /// (Medien-Namen enthalten nie „/“, also keine Überschneidung).
    public var medienFuerAnzeige: [String: Data] {
        var alle = Schriften.alle.merging(medien) { _, deck in deck }
        for (option, daten) in theme.bilder { alle[Deck.verweis(aufThemeBild: option)] = daten }
        return alle
    }

    /// Übernimmt eine Datei als Medium ins Deck.
    /// - Returns: der vereinheitlichte, im Deck eindeutige Name des Mediums.
    @discardableResult
    public mutating func fuegeMediumHinzu(dateiname: String, daten: Data) -> String {
        let name = freierMedienname(fuer: dateiname)
        medien[name] = daten
        return name
    }

    /// Löscht ein Medium; ein Video nimmt sein Standbild und seine Untertitel mit.
    public mutating func loescheMedium(_ name: String) {
        if let eigenes = zubehoer.removeValue(forKey: name) {
            for teil in [eigenes.standbild].compactMap({ $0 }) + eigenes.untertitel { medien[teil] = nil }
        }
        for video in Array(zubehoer.keys) {
            var z = zubehoer[video]!
            if z.standbild == name { z.standbild = nil }
            z.untertitel.removeAll { $0 == name }
            zubehoer[video] = z.istLeer ? nil : z
        }
        medien[name] = nil
        textalternativen[name] = nil
    }

    // MARK: Textalternative

    public func textalternative(vonMedium name: String) -> Textalternative {
        textalternativen[name] ?? Textalternative()
    }

    /// Setzt die Vorgabe für das `alt` des Mediums. Folien, die es schon enthalten, ändern sich nicht.
    public mutating func setzeTextalternative(_ textalternative: Textalternative, fuerMedium name: String) {
        textalternativen[name] = textalternative.istLeer ? nil : textalternative
    }

    /// `<img>` für das Medium mit seiner Textalternative – zum Einfügen in eine Slide.
    /// Ohne Textalternative fehlt `alt`, Regel „Textalternativen“ fordert dann eine ein.
    public func bildHTML(fuerMedium name: String) -> String {
        let src = FolienGeruest.maskiert(Deck.verweis(aufMedium: name))
        let alternative = textalternative(vonMedium: name)
        if alternative.dekorativ { return #"<img src="\#(src)" alt="">"# }
        let text = alternative.text.normalisiert
        // Ohne Textalternative kein alt: alt="" hieße „dekorativ“; so fordert Regel „Textalternativen“ sie ein.
        if text.isEmpty { return #"<img src="\#(src)">"# }
        return #"<img src="\#(src)" alt="\#(FolienGeruest.maskiert(text))">"#
    }

    /// Hintergrundbild einer Folie – immer dekorativ, unabhängig von der Textalternative.
    public func hintergrundHTML(fuerMedium name: String) -> String {
        Hintergrund.bild(name).bildHTML!
    }

    // MARK: Ersetzen

    /// Tauscht den Inhalt eines Mediums gegen eine neue Datei aus. Name, Textalternative und alle Verweise
    /// (auch der Hintergrund einer Folie) bleiben. Die Endung der neuen Datei muss zum Medium passen,
    /// denn der Name bleibt: Ein SVG unter dem Namen „logo.png“ würde nicht mehr angezeigt.
    public mutating func ersetzeMedium(_ name: String, durch daten: Data, dateiname: String) throws {
        guard medien[name] != nil else { throw MedienFehler.mediumFehlt(name) }
        func endung(_ datei: String) -> String {
            let e = (datei as NSString).pathExtension.lowercased()
            return e == "jpeg" ? "jpg" : e
        }
        guard Self.istUnterstuetztesMedium(dateiname), endung(dateiname) == endung(name) else { throw MedienFehler.andereArt }
        medien[name] = daten
    }

    // MARK: Umbenennen

    /// Benennt ein Medium um; die Endung bleibt, der Name wird vereinheitlicht.
    /// Verweise in Slides werden bewusst nicht angepasst – sie erscheinen danach als Verweisfehler.
    /// - Returns: der neue Name.
    @discardableResult
    public mutating func benenneMediumUm(_ name: String, in neuerName: String) throws -> String {
        let endung = (name as NSString).pathExtension
        var basis = neuerName.trimmingCharacters(in: .whitespaces)
        if Self.istUnterstuetztesMedium(basis) { basis = (basis as NSString).deletingPathExtension }
        let stamm = Self.vereinheitlicht(basis)
        guard !stamm.isEmpty else { throw MedienFehler.nameLeer }
        let ziel = endung.isEmpty ? stamm : "\(stamm).\(endung)"
        guard ziel != name else { return name }
        guard medien[ziel] == nil else { throw MedienFehler.nameVergeben(ziel) }
        medien[ziel] = medien.removeValue(forKey: name)
        textalternativen[ziel] = textalternativen.removeValue(forKey: name)
        // Die Zuordnung von Standbild und Untertiteln bleibt erhalten.
        zubehoer[ziel] = zubehoer.removeValue(forKey: name)
        for video in Array(zubehoer.keys) {
            var z = zubehoer[video]!
            if z.standbild == name { z.standbild = ziel }
            z.untertitel = z.untertitel.map { $0 == name ? ziel : $0 }
            zubehoer[video] = z
        }
        return ziel
    }

    /// Die Slides, die auf das Medium verweisen, in Deck-Reihenfolge.
    public func verwendungen(vonMedium name: String) -> [Slide.ID] {
        slides.filter { slide in
            Verweispruefung.verweise(in: slide).contains { Verweispruefung.mediumName(aus: $0) == name }
        }.map(\.id)
    }

    private func freierMedienname(fuer dateiname: String) -> String {
        let endung = (dateiname as NSString).pathExtension.lowercased()
        var basis = Self.vereinheitlicht((dateiname as NSString).deletingPathExtension)
        if basis.isEmpty { basis = "medium" }
        func name(_ zaehler: Int) -> String {
            let stamm = zaehler == 1 ? basis : "\(basis)-\(zaehler)"
            return endung.isEmpty ? stamm : "\(stamm).\(endung)"
        }
        var zaehler = 1
        while medien[name(zaehler)] != nil { zaehler += 1 }
        return name(zaehler)
    }

    /// Kleinbuchstaben, Umlaute ausgeschrieben, sonst nur a–z, 0–9 und Bindestriche.
    static func vereinheitlicht(_ text: String) -> String {
        let ersetzt = text.lowercased()
            .replacingOccurrences(of: "ä", with: "ae")
            .replacingOccurrences(of: "ö", with: "oe")
            .replacingOccurrences(of: "ü", with: "ue")
            .replacingOccurrences(of: "ß", with: "ss")
            .folding(options: .diacriticInsensitive, locale: nil)
        let teile = ersetzt.split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
        return teile.joined(separator: "-")
    }
}

/// Die Textalternative, die ein Medium beim Einfügen mitbringt.
public struct Textalternative: Codable, Equatable, Sendable {
    public var text: String
    /// Rein dekoratives Bild: `alt=""` (nach HTML implizit Rolle `presentation`).
    public var dekorativ: Bool

    public init(text: String = "", dekorativ: Bool = false) {
        self.text = text
        self.dekorativ = dekorativ
    }

    var istLeer: Bool { !dekorativ && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

public enum MedienFehler: Error, Equatable, LocalizedError {
    case nameLeer
    case nameVergeben(String)
    case mediumFehlt(String)
    case andereArt

    public var errorDescription: String? {
        switch self {
        case .mediumFehlt(let name): L("Ein Medium „\(name)“ gibt es im Deck nicht.")
        case .andereArt: L("Die neue Datei hat ein anderes Format als das Medium. Wähle eine Datei mit derselben Endung.")
        case .nameLeer: L("Der Name braucht mindestens einen Buchstaben oder eine Ziffer.")
        case .nameVergeben(let name): L("Ein Medium „\(name)“ gibt es im Deck schon.")
        }
    }
}

// MARK: - Verweisfehler

/// Ein Verweis in einer Slide auf ein Medium, das es im Deck nicht gibt.
/// Kein Befund: Er verletzt keine Regel des Regelwerks, sperrt aber ebenso Agent-Änderungen.
public struct Verweisfehler: Equatable, Sendable {
    public let slideID: Slide.ID
    public let verweis: String

    public init(slideID: Slide.ID, verweis: String) {
        self.slideID = slideID
        self.verweis = verweis
    }

    public var meldung: String {
        L("„\(verweis)“ gibt es im Deck nicht. Füge das Medium hinzu oder korrigiere den Verweis.")
    }
}

public enum Verweispruefung {
    /// Attribute, die auf eine Datei verweisen.
    private static let verweisAttribute: [(element: String, attribut: String)] = [
        ("img", "src"), ("source", "src"), ("image", "href"), ("use", "href"), ("object", "data"),
        ("video", "src"), ("video", "poster"), ("track", "src"),
    ]

    public static func pruefe(_ deck: Deck) -> [Verweisfehler] {
        deck.slides.flatMap { slide in
            verweise(in: slide)
                .filter { !existiert($0, in: deck) }
                .map { Verweisfehler(slideID: slide.id, verweis: $0) }
        }
    }

    public static func pruefe(_ slide: Slide, in deck: Deck) -> [Verweisfehler] {
        pruefe(Deck(sprache: deck.sprache, slides: [slide], medien: deck.medien))
    }

    /// Alle lokalen (relativen) Verweise einer Slide; externe und eingebettete Quellen zählen nicht.
    static func verweise(in slide: Slide) -> [String] {
        let hintergrund = slide.hintergrund?.bildQuelle.map { [$0] } ?? []
        return (hintergrund + HTMLFragment(slide.html).alleElemente.flatMap { element in
            verweisAttribute
                .filter { $0.element == element.name }
                .compactMap { element.attribut($0.attribut)?.trimmingCharacters(in: .whitespaces) }
        })
        .filter { !$0.isEmpty && !istExtern($0) }
    }

    private static func istExtern(_ verweis: String) -> Bool {
        let klein = verweis.lowercased()
        return ["http://", "https://", "data:", "//"].contains { klein.hasPrefix($0) } || klein.hasPrefix("#")
    }

    private static func existiert(_ verweis: String, in deck: Deck) -> Bool {
        mediumName(aus: verweis).map { deck.medien[$0] != nil } ?? false
    }

    /// Name des Mediums, auf das ein Verweis wie `medien/logo.png` zeigt; `nil` außerhalb des Medienordners.
    public static func mediumName(aus verweis: String) -> String? {
        let praefix = PackageNamen.medien + "/"
        guard verweis.hasPrefix(praefix) else { return nil }
        let name = String(verweis.dropFirst(praefix.count))
        let dekodiert = name.removingPercentEncoding ?? name
        return dekodiert.contains("/") || dekodiert.isEmpty ? nil : dekodiert
    }
}

// MARK: - Video (ADR 0014)

/// Angabe zur Audiodeskription eines Videos mit Ton (WCAG 1.2.5).
public enum Audiodeskription: String, Sendable, CaseIterable {
    /// Das Bild zeigt nichts, was man nicht hört.
    case nichtNoetig = "not-needed"
    /// Die Beschreibung ist im Ton enthalten.
    case imTon = "included"
}

/// Was der Dialog „Video“ abfragt.
public struct VideoAngaben: Equatable, Sendable {
    public var medium: String
    public var mitTon: Bool
    public var untertitel: String?
    public var audiodeskription: Audiodeskription?
    public var beschreibung: String
    public var standbild: String?

    public init(medium: String, mitTon: Bool, untertitel: String?, audiodeskription: Audiodeskription?,
                beschreibung: String, standbild: String?) {
        self.medium = medium
        self.mitTon = mitTon
        self.untertitel = untertitel
        self.audiodeskription = audiodeskription
        self.beschreibung = beschreibung
        self.standbild = standbild
    }
}

extension Deck {
    /// `<figure>` mit `<video>`; Untertitel in der Sprache des Decks beschriftet.
    public func videoHTML(_ a: VideoAngaben) -> String {
        func verweis(_ name: String) -> String { FolienGeruest.maskiert(Deck.verweis(aufMedium: name)) }
        var attribute = #"src="\#(verweis(a.medium))" controls"#
        if !a.mitTon { attribute += " muted" }
        if let standbild = a.standbild { attribute += #" poster="\#(verweis(standbild))""# }
        if a.mitTon, let ad = a.audiodeskription { attribute += #" data-audio-description="\#(ad.rawValue)""# }
        var zeilen = ["<figure>"]
        if a.mitTon, let untertitel = a.untertitel {
            let code = String(sprache.prefix(2)).lowercased()
            let name = Locale(identifier: sprache).localizedString(forLanguageCode: code)
                .map { $0.prefix(1).uppercased() + $0.dropFirst() } ?? sprache
            zeilen.append("  <video \(attribute)>")
            zeilen.append(#"    <track kind="captions" src="\#(verweis(untertitel))" srclang="\#(FolienGeruest.maskiert(sprache))" label="\#(FolienGeruest.maskiert(name))">"#)
            zeilen.append("  </video>")
        } else {
            zeilen.append("  <video \(attribute)></video>")
        }
        let beschreibung = a.beschreibung.normalisiert
        if !beschreibung.isEmpty { zeilen.append("  <figcaption>\(CodeBlock.maskiert(beschreibung))</figcaption>") }
        zeilen.append("</figure>")
        return zeilen.joined(separator: "\n")
    }
}

// MARK: - Zubehör eines Videos

/// Standbild und Untertitel-Dateien, die zu einem Video gehören. Die Dateien liegen wie alle Medien in `medien/`;
/// in der Medienliste erscheinen sie nicht eigens, sondern nur in den Details ihres Videos (ADR 0014).
public struct VideoZubehoer: Codable, Equatable, Sendable {
    public var standbild: String?
    public var untertitel: [String]

    public init(standbild: String? = nil, untertitel: [String] = []) {
        self.standbild = standbild
        self.untertitel = untertitel
    }

    var istLeer: Bool { standbild == nil && untertitel.isEmpty }
}

extension Deck {
    public func zubehoer(vonVideo video: String) -> VideoZubehoer {
        zubehoer[video] ?? VideoZubehoer()
    }

    /// Gehört das Medium als Standbild oder Untertitel zu einem Video?
    public func istZubehoer(_ name: String) -> Bool {
        zubehoer.values.contains { $0.standbild == name || $0.untertitel.contains(name) }
    }

    /// Die Medien der Medienliste: alles außer dem Zubehör von Videos.
    public var hauptmedien: [String] {
        medien.keys.filter { !istZubehoer($0) }.sorted()
    }

    /// Setzt oder ersetzt das Standbild eines Videos.
    @discardableResult
    public mutating func fuegeStandbildHinzu(_ daten: Data, zuVideo video: String) -> String {
        if let alt = zubehoer[video]?.standbild { medien[alt] = nil }
        let name = fuegeMediumHinzu(dateiname: Deck.standbildName(fuerVideo: video), daten: daten)
        zubehoer[video, default: VideoZubehoer()].standbild = name
        return name
    }

    @discardableResult
    public mutating func fuegeUntertitelHinzu(dateiname: String, daten: Data, zuVideo video: String) -> String {
        let name = fuegeMediumHinzu(dateiname: dateiname, daten: daten)
        zubehoer[video, default: VideoZubehoer()].untertitel.append(name)
        return name
    }

    public mutating func entferneUntertitel(_ name: String, vonVideo video: String) {
        zubehoer[video]?.untertitel.removeAll { $0 == name }
        if zubehoer[video]?.istLeer == true { zubehoer[video] = nil }
        medien[name] = nil
    }

    /// Das Video, zu dem eine lose hinzugefügte Untertitel-Datei dem Namen nach gehört:
    /// `demo.vtt` oder `demo.de.vtt` zu `demo.mp4`.
    public func videoFuerUntertitel(_ dateiname: String) -> String? {
        var stamm = (dateiname as NSString).deletingPathExtension
        let videos = medien.keys.filter { Deck.art(vonMedium: $0) == .video }
        func passend(_ s: String) -> String? {
            let vereinheitlicht = Deck.vereinheitlicht(s)
            return videos.sorted().first { Deck.vereinheitlicht(($0 as NSString).deletingPathExtension) == vereinheitlicht }
        }
        if let video = passend(stamm) { return video }
        stamm = (stamm as NSString).deletingPathExtension
        return passend(stamm)
    }
}

extension Data {
    /// Günstiger Kennwert für Zwischenspeicher der Vorschau: Größe plus Anfang und Ende der Daten.
    /// Erkennt ein ersetztes Medium auch bei gleicher Größe, ohne große Videos ganz zu lesen.
    public var kennwert: String {
        var hasher = Hasher()
        hasher.combine(prefix(4096))
        hasher.combine(suffix(4096))
        return "\(count)-\(hasher.finalize())"
    }
}
