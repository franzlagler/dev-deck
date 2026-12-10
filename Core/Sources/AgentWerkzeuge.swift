import Foundation

/// Ergebnis eines Werkzeugaufrufs: geht als `tool_result` an den Agent zurück.
public struct WerkzeugErgebnis: Equatable, Sendable {
    public let inhalt: JSONWert
    public let istFehler: Bool
    /// Kurze Zeile für den Chat-Verlauf, z. B. „Folie 3 geändert“; `nil` bei reinen Lesezugriffen.
    public let protokoll: String?

    public init(inhalt: JSONWert, istFehler: Bool, protokoll: String?) {
        self.inhalt = inhalt
        self.istFehler = istFehler
        self.protokoll = protokoll
    }

    public static func ok(_ inhalt: JSONWert, protokoll: String? = nil) -> Self {
        Self(inhalt: inhalt, istFehler: false, protokoll: protokoll)
    }

    public static func fehler(_ art: String, _ meldung: String, extra: [String: JSONWert] = [:],
                       protokoll: String? = nil) -> Self {
        var objekt = extra
        objekt["fehler"] = .text(art)
        objekt["meldung"] = .text(meldung)
        return Self(inhalt: .objekt(objekt), istFehler: true, protokoll: protokoll)
    }
}

/// Die Werkzeuge, über die der Agent ein Deck liest und verändert (ADR 0002).
///
/// - Jede Änderung muss befund- und verweisfehlerfrei sein, sonst wird sie abgelehnt.
/// - Schreibkonflikte: Der Agent darf eine Slide nur komplett schreiben, wenn sie seit seinem
///   letzten Lesen unverändert ist; Textstellen-Ersetzungen müssen die Stelle eindeutig finden.
public struct AgentWerkzeuge: Sendable {
    /// Stand jeder Slide, wie der Agent ihn zuletzt gelesen oder selbst geschrieben hat.
    private var gelesen: [Slide.ID: String] = [:]
    private let regelwerk: Regelwerk

    public init(regelwerk: Regelwerk = .standard) {
        self.regelwerk = regelwerk
    }

    /// - Parameter rechte: was der Nutzer dem Agenten erlaubt hat (Einstellungen ▸ Agent); ohne Angabe gilt alles.
    public mutating func fuehreAus(name: String, eingabe: JSONWert, deck: inout Deck,
                                   ausgewaehlteSlide: Slide.ID? = nil, rechte: AgentRechte = .loeschen) -> WerkzeugErgebnis {
        if let noetig = AgentRechte.benoetigt(werkzeug: name), rechte < noetig {
            return .fehler("nicht_erlaubt", rechte.meldung(fuer: name, benoetigt: noetig))
        }
        do {
            switch name {
            case "kontext_lesen":
                let kontext = (try? JSONWert.lies(AgentKontext.nachricht(fuer: deck, ausgewaehlteSlide: ausgewaehlteSlide))) ?? [:]
                if let id = ausgewaehlteSlide, let slide = deck.slides.first(where: { $0.id == id }) {
                    gelesen[id] = slide.html  // die ausgewählte Slide ist damit gelesen
                }
                return .ok(kontext)
            case "deck_ueberblick": return Self.ueberblick(deck, regelwerk: regelwerk)
            case "slide_lesen": return try lies(eingabe, deck)
            case "slide_anlegen": return try lege(eingabe, &deck)
            case "slide_ersetzen": return try ersetze(eingabe, &deck)
            case "slide_schreiben": return try schreibe(eingabe, &deck)
            case "slides_anordnen": return try ordne(eingabe, &deck)
            case "slide_loeschen": return try loesche(eingabe, &deck)
            case "sprache_setzen": return try setzeSprache(eingabe, &deck)
            case "medien_auflisten": return Self.medien(deck)
            case "theme_lesen": return Self.theme(deck)
            case "regeln_lesen": return Self.regeln()
            case "hintergrund_setzen": return try setzeHintergrund(eingabe, &deck)
            case "folienart_setzen": return try setzeFolienart(eingabe, &deck)
            case "notizen_lesen":
                let id = try eingabe.pflichtText("slide_id")
                guard let (index, slide) = Self.finde(id, in: deck) else { return Self.unbekannt(id) }
                return .ok(["slide_id": .text(id), "nummer": .zahl(Double(index + 1)), "notizen": .text(slide.notizen)])
            case "notizen_schreiben":
                let id = try eingabe.pflichtText("slide_id")
                let notizen = try eingabe.pflichtText("notizen")
                guard let (index, _) = Self.finde(id, in: deck) else { return Self.unbekannt(id) }
                deck.slides[index].notizen = notizen
                return .ok(["slide_id": .text(id)], protokoll: "Notizen zu Folie \(index + 1) geändert")
            default: return .fehler("unbekanntes_werkzeug", "Das Werkzeug „\(name)“ gibt es nicht.")
            }
        } catch let fehler as Eingabefehler {
            return .fehler("ungueltige_eingabe", fehler.meldung)
        } catch {
            return .fehler("intern", "\(error)")
        }
    }

    // MARK: - Werkzeuge

    private mutating func lies(_ e: JSONWert, _ deck: Deck) throws -> WerkzeugErgebnis {
        let id = try e.pflichtText("slide_id")
        guard let (index, slide) = Self.finde(id, in: deck) else { return Self.unbekannt(id) }
        gelesen[id] = slide.html
        let befunde = regelwerk.pruefe(deck).filter { $0.slideID == id }
        return .ok([
            "slide_id": .text(id),
            "nummer": .zahl(Double(index + 1)),
            "html": .text(slide.html),
            "folienart": .text(slide.folienart.rawValue),
            "hintergrund": slide.hintergrund.map { $0.json(theme: deck.theme) } ?? .null,
            "befunde": .liste(befunde.map(\.json)),
            "verstoesse": .zahl(Double(befunde.verstoesse.count)),
            "zu_pruefen": .zahl(Double(befunde.zuPruefen.count)),
            "verweisfehler": .liste(Verweispruefung.pruefe(slide, in: deck).map(\.json)),
        ])
    }

    private mutating func lege(_ e: JSONWert, _ deck: inout Deck) throws -> WerkzeugErgebnis {
        let html = try e.pflichtText("html")
        let bezug = try e.optionalText("nach_slide_id")
        if let bezug, Self.finde(bezug, in: deck) == nil { return Self.unbekannt(bezug) }

        var neu = deck
        let id = neu.neueSlide(nach: bezug)
        neu.setzeHTML(html, fuer: id)
        if let abgelehnt = pruefe(id, in: neu, aktion: "angelegt") { return abgelehnt }

        deck = neu
        gelesen[id] = html
        let nummer = deck.slides.firstIndex { $0.id == id }! + 1
        return .ok(["slide_id": .text(id), "nummer": .zahl(Double(nummer))], protokoll: "Folie \(nummer) angelegt")
    }

    private mutating func ersetze(_ e: JSONWert, _ deck: inout Deck) throws -> WerkzeugErgebnis {
        let id = try e.pflichtText("slide_id")
        let alt = try e.pflichtText("alt")
        let neuText = try e.pflichtText("neu")
        guard let (index, slide) = Self.finde(id, in: deck) else { return Self.unbekannt(id) }
        guard gelesen[id] != nil else {
            return .fehler("nicht_gelesen", "Lies die Slide mit slide_lesen, bevor du sie änderst.")
        }
        guard !alt.isEmpty else { throw Eingabefehler(meldung: "„alt“ darf nicht leer sein.") }

        let treffer = slide.html.components(separatedBy: alt).count - 1
        if treffer == 0 {
            return .fehler("schreibkonflikt",
                           "Die Textstelle steht so nicht (mehr) in der Slide – sie wurde vermutlich gerade vom Nutzer geändert. Lies die Slide neu und versuche es erneut.",
                           protokoll: "Schreibkonflikt bei Folie \(index + 1), lese neu")
        }
        if treffer > 1 {
            return .fehler("mehrdeutig",
                           "Die Textstelle kommt \(treffer)-mal vor. Nimm mehr umgebenden Text in „alt“ auf, damit sie eindeutig ist.")
        }

        var neu = deck
        neu.setzeHTML(slide.html.replacingOccurrences(of: alt, with: neuText), fuer: id)
        if let abgelehnt = pruefe(id, in: neu, aktion: "geändert") { return abgelehnt }

        deck = neu
        gelesen[id] = neu.slides[index].html
        return .ok(["slide_id": .text(id), "html": .text(neu.slides[index].html)],
                   protokoll: "Folie \(index + 1) geändert")
    }

    private mutating func schreibe(_ e: JSONWert, _ deck: inout Deck) throws -> WerkzeugErgebnis {
        let id = try e.pflichtText("slide_id")
        let html = try e.pflichtText("html")
        guard let (index, slide) = Self.finde(id, in: deck) else { return Self.unbekannt(id) }
        guard let stand = gelesen[id] else {
            return .fehler("nicht_gelesen", "Lies die Slide mit slide_lesen, bevor du sie überschreibst.")
        }
        guard stand == slide.html else {
            return .fehler("schreibkonflikt",
                           "Die Slide wurde seit deinem letzten Lesen geändert, vermutlich vom Nutzer. Lies sie neu und baue seine Änderung ein.",
                           protokoll: "Schreibkonflikt bei Folie \(index + 1), lese neu")
        }

        var neu = deck
        neu.setzeHTML(html, fuer: id)
        if let abgelehnt = pruefe(id, in: neu, aktion: "geändert") { return abgelehnt }

        deck = neu
        gelesen[id] = html
        return .ok(["slide_id": .text(id)], protokoll: "Folie \(index + 1) geändert")
    }

    private func ordne(_ e: JSONWert, _ deck: inout Deck) throws -> WerkzeugErgebnis {
        guard let ids = e["slide_ids"]?.liste?.compactMap(\.text) else {
            throw Eingabefehler(meldung: "„slide_ids“ muss eine Liste von Slide-IDs sein.")
        }
        let vorhanden = deck.slides.map(\.id)
        guard ids.count == vorhanden.count, Set(ids) == Set(vorhanden) else {
            return .fehler("ungueltige_eingabe",
                           "„slide_ids“ muss jede Slide des Decks genau einmal enthalten: \(vorhanden.joined(separator: ", ")).")
        }
        let nachID = Dictionary(uniqueKeysWithValues: deck.slides.map { ($0.id, $0) })
        deck.slides = ids.map { nachID[$0]! }
        return .ok(["reihenfolge": .liste(ids.map { .text($0) })], protokoll: "Folien umsortiert")
    }

    private mutating func loesche(_ e: JSONWert, _ deck: inout Deck) throws -> WerkzeugErgebnis {
        let id = try e.pflichtText("slide_id")
        guard let (index, slide) = Self.finde(id, in: deck) else { return Self.unbekannt(id) }
        deck.loescheSlide(id)
        gelesen[id] = nil
        let titel = slide.folientitel.map { " „\($0)“" } ?? ""
        return .ok(["geloescht": .text(id)], protokoll: "Folie \(index + 1)\(titel) gelöscht")
    }

    private func setzeSprache(_ e: JSONWert, _ deck: inout Deck) throws -> WerkzeugErgebnis {
        let sprache = try e.pflichtText("sprache")
        guard SpracheRegel.istGueltig(sprache) else {
            return .fehler("befund", "„\(sprache)“ ist keine gültige Sprachangabe. Verwende z. B. „de“, „en“ oder „de-AT“.")
        }
        deck.sprache = sprache
        return .ok(["sprache": .text(sprache)], protokoll: "Sprache auf „\(sprache)“ gesetzt")
    }

    private func setzeFolienart(_ e: JSONWert, _ deck: inout Deck) throws -> WerkzeugErgebnis {
        let id = try e.pflichtText("slide_id")
        let wert = try e.pflichtText("folienart")
        guard let art = Folienart(rawValue: wert) else {
            throw Eingabefehler(meldung: "„folienart“ ist eine von: \(Folienart.allCases.map(\.rawValue).joined(separator: ", ")).")
        }
        guard let (index, _) = Self.finde(id, in: deck) else { return Self.unbekannt(id) }
        deck.setzeFolienart(art, fuer: id)
        return .ok(["slide_id": .text(id), "folienart": .text(art.rawValue)],
                   protokoll: "Folienart von Folie \(index + 1) auf „\(art.name)“ gesetzt")
    }

    private func setzeHintergrund(_ e: JSONWert, _ deck: inout Deck) throws -> WerkzeugErgebnis {
        let id = try e.pflichtText("slide_id")
        let art = try e.pflichtText("art")
        guard let (index, slide) = Self.finde(id, in: deck) else { return Self.unbekannt(id) }
        let farben = (e["farben"]?.liste ?? []).compactMap(\.text)
        func pruefeFarben(_ anzahl: Int) throws {
            guard farben.count == anzahl, farben.allSatisfy(Hintergrund.istGueltig) else {
                throw Eingabefehler(meldung: "„farben“ braucht \(anzahl == 1 ? "eine Farbe" : "zwei Farben"): eigene als #rrggbb oder eine Theme-Farbe als var(--color-…).")
            }
        }
        let hintergrund: Hintergrund?
        switch art {
        case "keiner": hintergrund = nil
        case "farbe":
            try pruefeFarben(1)
            hintergrund = .farbe(farben[0])
        case "verlauf":
            try pruefeFarben(2)
            let wert = try e.optionalText("richtung") ?? Hintergrund.Richtung.nachUnten.rawValue
            guard let richtung = Hintergrund.Richtung(rawValue: wert) else {
                throw Eingabefehler(meldung: "„richtung“ ist eine von: \(Hintergrund.Richtung.allCases.map(\.rawValue).joined(separator: ", ")).")
            }
            hintergrund = .verlauf(farben[0], farben[1], richtung: richtung)
        case "bild":
            let medium = try e.pflichtText("medium")
            let wert = try e.optionalText("darstellung") ?? Hintergrund.Darstellung.fuellen.rawValue
            guard let darstellung = Hintergrund.Darstellung(rawValue: wert) else {
                throw Eingabefehler(meldung: "„darstellung“ ist „cover“ (Füllen) oder „contain“ (Einpassen).")
            }
            guard deck.medien[medium] != nil else {
                return .fehler("unbekanntes_medium", "Ein Medium „\(medium)“ gibt es nicht. Hole dir die Namen mit medien_auflisten.")
            }
            hintergrund = .bild(medium, darstellung: darstellung)
        default:
            throw Eingabefehler(meldung: "„art“ ist eine von: keiner, farbe, verlauf, bild.")
        }

        var neu = deck
        neu.setzeHintergrund(hintergrund, fuer: id)
        let geaendert = neu.slides[index]
        let befunde = regelwerk.pruefe(geaendert)
            + HintergrundRegel().pruefeDeck(Deck(sprache: neu.sprache, slides: [geaendert], theme: neu.theme))
        let neueBefunde = befunde.filter { $0.regel == .hintergrund && !regelwerk.pruefe(slide).contains($0) }
        guard neueBefunde.isEmpty else {
            return .fehler("befund", "Der Hintergrund wurde nicht gesetzt, weil die Slide damit Befunde hätte.",
                           extra: ["befunde": .liste(neueBefunde.map(\.json))])
        }
        deck = neu
        var antwort: [String: JSONWert] = ["slide_id": .text(id),
                                           "hintergrund": hintergrund.map { $0.json(theme: deck.theme) } ?? .null]
        if let schrift = hintergrund?.schriftfarben(fuer: deck.theme) { antwort["schriftfarben"] = .text(schrift.rawValue) }
        return .ok(.objekt(antwort), protokoll: "Hintergrund von Folie \(index + 1) geändert")
    }

    // MARK: - Hilfen

    /// Prüft eine geänderte Slide; liefert eine Ablehnung, wenn sie Befunde oder Verweisfehler hat.
    private func pruefe(_ id: Slide.ID, in deck: Deck, aktion: String) -> WerkzeugErgebnis? {
        guard let slide = deck.slides.first(where: { $0.id == id }) else { return nil }
        // Nur nachgewiesene Verstöße sperren; was die App nicht sicher beurteilen kann, bleibt Sache des Nutzers.
        let befunde = regelwerk.pruefe(slide).verstoesse
        let verweise = Verweispruefung.pruefe(slide, in: deck)
        let schritte = CodeSchritte.fehler(in: slide)
        guard !befunde.isEmpty || !verweise.isEmpty || !schritte.isEmpty else { return nil }
        return .fehler("befund",
                       "Die Änderung wurde nicht übernommen, weil die Slide danach Befunde, Verweisfehler oder Schrittfehler hätte. Behebe sie und versuche es erneut.",
                       extra: ["befunde": .liste(befunde.map(\.json)),
                               "verweisfehler": .liste(verweise.map(\.json)),
                               "schrittfehler": .liste(schritte.map { .text($0.meldung) })])
    }

    static func finde(_ id: Slide.ID, in deck: Deck) -> (Int, Slide)? {
        deck.slides.firstIndex { $0.id == id }.map { ($0, deck.slides[$0]) }
    }

    static func unbekannt(_ id: String) -> WerkzeugErgebnis {
        .fehler("unbekannte_slide", "Eine Slide mit der ID „\(id)“ gibt es nicht. Hole dir die IDs mit deck_ueberblick.")
    }

    static func ueberblick(_ deck: Deck, regelwerk: Regelwerk) -> WerkzeugErgebnis {
        let befunde = regelwerk.pruefe(deck)
        let verweise = Verweispruefung.pruefe(deck)
        return .ok([
            "sprache": .text(deck.sprache),
            "slides": .liste(deck.slides.enumerated().map { index, slide in
                [
                    "slide_id": .text(slide.id),
                    "nummer": .zahl(Double(index + 1)),
                    "folientitel": slide.folientitel.map { .text($0) } ?? .null,
                    "verstoesse": .zahl(Double(befunde.verstoesse.filter { $0.slideID == slide.id }.count)),
                    "zu_pruefen": .zahl(Double(befunde.zuPruefen.filter { $0.slideID == slide.id }.count)),
                    "verweisfehler": .zahl(Double(verweise.filter { $0.slideID == slide.id }.count)),
                ]
            }),
            "deck_befunde": .liste(befunde.filter(\.betrifftDeck).map(\.json)),
        ])
    }

    /// Alle Regeln mit Nummer, Prüfart und WCAG-Kriterien, dazu die Schreibhilfen nur für den Agent (ADR 0033, 0034).
    static func regeln() -> WerkzeugErgebnis {
        .ok([
            "pruefregeln": .liste(Regelkatalog.alle.map { info in
                [
                    "kennung": .text(info.kennung),
                    "gruppe": .text(info.gruppe.rawValue), "pruefart": .text(info.pruefart.rawValue),
                    "titel": .text(info.titel), "pruefung": .text(info.pruefung), "behebung": .text(info.behebung),
                    "stufen": .liste(info.stufen.map { .text($0.rawValue) }),
                    "wcag": .liste(info.kriterien.map {
                        ["nummer": .text($0.nummer), "name": .text($0.name), "stufe": .text($0.stufe)]
                    }),
                ]
            }),
            "schreibhilfen": .liste(AgentSchreibhilfen.alle.map { ["titel": .text($0.titel), "text": .text($0.text)] }),
        ])
    }

    static func theme(_ deck: Deck) -> WerkzeugErgebnis {
        let theme = deck.theme
        return .ok([
            "name": .text(theme.name),
            "tokens": .liste(TokenSchema.tokens.map { token in
                [
                    "name": .text("--\(token.name)"),
                    "wert": .text(theme.wert(token.name)),
                    "beschreibung": .text(token.beschreibung),
                ]
            }),
            // Slides gestalten über Klassen (ADR 0019): Größenklassen mit ihrer Größe in Folienpixeln.
            "groessenklassen": .objekt(Dictionary(uniqueKeysWithValues: Groessenstufe.allCases.map {
                ($0.klasse, JSONWert.text(TypoSkala.px(theme.groesse($0))))
            })),
            "gestaltung": .objekt(Dictionary(uniqueKeysWithValues: GestaltungsSchema.optionen.map { ($0.name, JSONWert.text(theme.gestaltung($0.name))) })),
            "kontrastpaare": .liste(theme.kontrastpaare.map { paar in
                let ist = Farbe(css: theme.wert(paar.vordergrund))
                    .flatMap { v in Farbe(css: theme.wert(paar.hintergrund)).map { v.kontrast(zu: $0) } } ?? 0
                return [
                    "vordergrund": .text("--\(paar.vordergrund)"),
                    "hintergrund": .text("--\(paar.hintergrund)"),
                    "minimum": .zahl(paar.minimum),
                    "kontrast": .zahl((ist * 100).rounded() / 100),
                    "erfuellt": .bool(ist >= paar.minimum),
                ]
            }),
        ])
    }

    /// Hauptmedien; Standbild und Untertitel eines Videos stehen bei ihm (ADR 0014).
    static func medien(_ deck: Deck) -> WerkzeugErgebnis {
        .ok(["medien": .liste(deck.hauptmedien.map { name in
            var eintrag: [String: JSONWert] = [
                "name": .text(name),
                "verweis": .text(Deck.verweis(aufMedium: name)),
                "verwendet_in": .liste(deck.verwendungen(vonMedium: name).map { .text($0) }),
            ]
            switch Deck.art(vonMedium: name) {
            case .video:
                let zubehoer = deck.zubehoer(vonVideo: name)
                eintrag["art"] = "video"
                eintrag["standbild"] = zubehoer.standbild.map { .text(Deck.verweis(aufMedium: $0)) } ?? .null
                eintrag["untertitel"] = .liste(zubehoer.untertitel.map { .text(Deck.verweis(aufMedium: $0)) })
            case .bild, .untertitel:
                eintrag["art"] = "bild"
                eintrag["textalternative"] = .text(deck.textalternative(vonMedium: name).text)
                eintrag["dekorativ"] = .bool(deck.textalternative(vonMedium: name).dekorativ)
                eintrag["img"] = .text(deck.bildHTML(fuerMedium: name))
            }
            return .objekt(eintrag)
        })])
    }
}

struct Eingabefehler: Error {
    let meldung: String
}

private extension JSONWert {
    func pflichtText(_ schluessel: String) throws -> String {
        guard let wert = self[schluessel]?.text else {
            throw Eingabefehler(meldung: "Pflichtfeld „\(schluessel)“ fehlt oder ist kein Text.")
        }
        return wert
    }

    func optionalText(_ schluessel: String) throws -> String? {
        switch self[schluessel] {
        case nil, .null?: return nil
        case .text(let t)?: return t
        default: throw Eingabefehler(meldung: "„\(schluessel)“ muss Text sein.")
        }
    }
}

extension Befund {
    var json: JSONWert {
        ["regel": .text(regel.rawValue), "stufe": .text(stufe.rawValue),
         "slide_id": slideID.map { .text($0) } ?? .null, "meldung": .text(meldung)]
    }
}

extension Verweisfehler {
    var json: JSONWert {
        ["slide_id": .text(slideID), "verweis": .text(verweis), "meldung": .text(meldung)]
    }
}

// MARK: - Definitionen für die API

extension AgentWerkzeuge {
    private static func werkzeug(_ name: String, _ beschreibung: String,
                                 _ eigenschaften: [String: JSONWert] = [:], pflicht: [String] = []) -> JSONWert {
        [
            "name": .text(name),
            "description": .text(beschreibung),
            "eager_input_streaming": true,
            "input_schema": [
                "type": "object",
                "properties": .objekt(eigenschaften),
                "required": .liste(pflicht.map { .text($0) }),
                "additionalProperties": false,
            ],
        ]
    }

    private static func text(_ beschreibung: String) -> JSONWert {
        ["type": "string", "description": .text(beschreibung)]
    }

    public static let definitionen: [JSONWert] = [
        werkzeug("kontext_lesen",
                 "Liefert den aktuellen Arbeitskontext in Dev Deck: die vom Nutzer ausgewählte Slide samt HTML, die Folienliste, Sprache, Medien sowie alle Befunde und Verweisfehler. Rufe es zu Beginn jedes Auftrags auf und immer, wenn sich der Nutzer auf „diese Slide“ oder „hier“ bezieht."),
        werkzeug("deck_ueberblick",
                 "Liefert Sprache, alle Slides (ID, Nummer, Folientitel, Anzahl Befunde) und Deck-Befunde. Rufe es auf, wenn du den aktuellen Aufbau des Decks brauchst, etwa nach eigenen Änderungen."),
        werkzeug("slide_lesen",
                 "Liest das HTML einer Slide samt Befunden und Verweisfehlern. Pflicht, bevor du eine Slide mit slide_ersetzen oder slide_schreiben änderst – und erneut nach einem Schreibkonflikt.",
                 ["slide_id": text("ID der Slide")], pflicht: ["slide_id"]),
        werkzeug("slide_anlegen",
                 "Legt eine neue Slide an. Das HTML ist ein Fragment (kein <html>/<body>) mit genau einer <h2> als Folientitel. Wird abgelehnt, wenn die Slide Befunde oder Verweisfehler hätte.",
                 ["html": text("HTML-Fragment der Slide"),
                  "nach_slide_id": text("Slide, nach der die neue eingefügt wird; weglassen für das Ende")],
                 pflicht: ["html"]),
        werkzeug("slide_ersetzen",
                 "Ersetzt eine exakte, eindeutige Textstelle im HTML einer Slide. Bevorzugtes Werkzeug für Änderungen: Gleichzeitige Änderungen des Nutzers an anderen Stellen bleiben erhalten. Wird abgelehnt bei Befunden, Verweisfehlern oder wenn die Stelle nicht (mehr) eindeutig vorkommt.",
                 ["slide_id": text("ID der Slide"),
                  "alt": text("Exakter bisheriger Text, mit genug Umgebung, um eindeutig zu sein"),
                  "neu": text("Ersatztext")],
                 pflicht: ["slide_id", "alt", "neu"]),
        werkzeug("slide_schreiben",
                 "Überschreibt das gesamte HTML einer Slide. Nur für große Umbauten; nur erlaubt, wenn die Slide seit deinem letzten slide_lesen unverändert ist (sonst Schreibkonflikt).",
                 ["slide_id": text("ID der Slide"), "html": text("Vollständiges neues HTML-Fragment")],
                 pflicht: ["slide_id", "html"]),
        werkzeug("slides_anordnen",
                 "Legt die Reihenfolge aller Slides fest. Die Liste muss jede Slide-ID des Decks genau einmal enthalten.",
                 ["slide_ids": ["type": "array", "items": ["type": "string"],
                                "description": "Alle Slide-IDs in der neuen Reihenfolge"]],
                 pflicht: ["slide_ids"]),
        werkzeug("slide_loeschen",
                 "Löscht eine Slide. Nur, wenn der Nutzer das Entfernen ausdrücklich verlangt oder es zum Auftrag gehört.",
                 ["slide_id": text("ID der Slide")], pflicht: ["slide_id"]),
        werkzeug("sprache_setzen",
                 "Setzt die Sprache des Decks als BCP-47-Angabe, z. B. „de“, „en“ oder „de-AT“.",
                 ["sprache": text("Sprachangabe")], pflicht: ["sprache"]),
        werkzeug("theme_lesen",
                 "Liefert das Theme des Decks: die Größenklassen (size-sm bis size-4xl) mit ihren Pixelwerten, die Gestaltungsoptionen, die Kontrastpaare und die Tokens mit ihren Werten (Theme-Farben für hintergrund_setzen). Gestalte Slides über Klassen, nicht über Tokens. Das Theme selbst kannst du nicht ändern."),
        werkzeug("regeln_lesen",
                 "Liefert alle Prüfregeln mit Nummer, Prüfung, Behebung, Stufe (verstoss oder zu_pruefen) und WCAG-Kriterien, dazu Schreibhilfen, die nur für dich gelten (Code, Farben, Bausteine, Eigenschaften der Folie). Nutze es, wenn du unsicher bist, wie eine Slide richtig aussieht, oder um einen Befund zu verstehen."),
        werkzeug("hintergrund_setzen",
                 "Setzt den Hintergrund einer Slide – eine Eigenschaft außerhalb des HTML. Farben sind Theme-Farben (var(--color-…)) oder eigene (#rrggbb); die Schriftfarben wählt die App automatisch und lehnt ab, wenn keine an jeder Stelle genug Kontrast hat. Ein Bild auf jeder Folie, immer dekorativ; den Kontrast sichert die App. Schreibe nie ein <img class=\"background\"> oder eigene Hintergrundfarben ins HTML.",
                 ["slide_id": text("ID der Slide"),
                  "art": ["type": "string", "enum": ["keiner", "farbe", "verlauf", "bild"],
                          "description": "keiner = wie im Theme"],
                  "farben": ["type": "array", "items": ["type": "string"],
                             "description": "Bei farbe eine, bei verlauf zwei Farben: Theme-Farbe als var(--color-…) (zieht mit dem Theme mit) oder eigene als #rrggbb"],
                  "richtung": ["type": "string", "enum": ["to-bottom", "to-right", "to-bottom-right", "radial"],
                               "description": "Richtung des Verlaufs; Standard to-bottom"],
                  "medium": text("Bei bild: Name des Mediums aus medien_auflisten"),
                  "darstellung": ["type": "string", "enum": ["cover", "contain"],
                                  "description": "Bei bild: cover füllt die Folie (Standard), contain passt das Bild ein"]],
                 pflicht: ["slide_id", "art"]),
        werkzeug("folienart_setzen",
                 "Setzt die Folienart einer Slide – eine Eigenschaft außerhalb des HTML. Die App legt die passende Hülle um den Inhalt: titelfolie (<h2> mit Untertitel), section (Kapiteltrenner mit <p>Teil n</p> und <h2>), statement (Aussage oder Frage als <h2>, groß und mittig), agenda (<h2>Agenda</h2> mit einer gewöhnlichen <ol>, jeder Punkt mit optionaler Unterzeile als <p>), vollbild (ein Bild über die ganze Folie: <h2 class=\"visually-hidden\">, <figure> mit <img> und optional <figcaption>), standard (freie Folie: Das HTML gestaltet mit Klassen). Schreibe die Hülle nie selbst ins HTML.",
                 ["slide_id": text("ID der Slide"),
                  "folienart": ["type": "string", "enum": ["standard", "titelfolie", "agenda", "section", "statement", "vollbild"],
                                "description": "Die neue Folienart"]],
                 pflicht: ["slide_id", "folienart"]),
        werkzeug("notizen_lesen",
                 "Liest die Speaker Notes einer Slide: Text nur für den Vortragenden, kein Folieninhalt.",
                 ["slide_id": text("ID der Slide")], pflicht: ["slide_id"]),
        werkzeug("notizen_schreiben",
                 "Ersetzt die Speaker Notes einer Slide. Reiner Text mit einfachem Markdown (Absätze, Listen, **fett**). Nutze es, wenn der Nutzer Notizen, Sprechtext oder Hinweise für den Vortrag möchte.",
                 ["slide_id": text("ID der Slide"), "notizen": text("Vollständiger neuer Notiztext")],
                 pflicht: ["slide_id", "notizen"]),
        werkzeug("medien_auflisten",
                 "Listet die Medien (Bilder) des Decks mit ihrem Verweis für src-Attribute, der vom Nutzer hinterlegten Textalternative, einem fertigen <img>-Tag zum Einfügen und den Slides, die sie verwenden. Übernimm die hinterlegte Textalternative, wenn sie zum Zusammenhang passt; ist sie leer, formuliere eine. Andere Bilder als diese gibt es nicht; du kannst keine hinzufügen oder entfernen."),
    ]
}

extension Hintergrund {
    /// Der Hintergrund für den Agent, samt der Schriftfarben, die die App dafür gewählt hat.
    func json(theme: Theme) -> JSONWert {
        var objekt: [String: JSONWert] = ["art": .text(art.rawValue)]
        switch art {
        case .farbe: objekt["farben"] = .liste(farben.map { .text($0) })
        case .verlauf:
            objekt["farben"] = .liste(farben.map { .text($0) })
            objekt["richtung"] = .text(richtung.rawValue)
        case .bild:
            objekt["medium"] = medium.map { .text($0) } ?? .null
            objekt["darstellung"] = .text(darstellung.rawValue)
        }
        if let schrift = schriftfarben(fuer: theme) { objekt["schriftfarben"] = .text(schrift.rawValue) }
        return .objekt(objekt)
    }
}
