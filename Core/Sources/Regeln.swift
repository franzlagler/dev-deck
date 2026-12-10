import Foundation

// Die einzelnen Regeln des Regelwerks: der automatisch prüfbare Teil von WCAG 2.1 AA.
// Regel „Kontrast im Theme“ (Kontrast) steht in ThemeRegeln.swift, weil sie das Theme prüft. Die Nummern sind lückenlos (ADR 0033).

/// Regel „Folientitel“: Jede Slide hat einen Folientitel (<h2>); mehrere sind nur ein Hinweis (WCAG 2.4.6, 1.3.1).
struct FolientitelRegel: Regel {
    let id = RegelID.folientitel

    func pruefe(_ slide: Slide) -> [Befund] {
        // Kein Titel ist ein Verstoß; mehrere <h2> sind kein Fehler nach WCAG, nur ein Hinweis (ADR 0040).
        let beschriftet = HTMLFragment(slide.html).elemente("h2").filter { !$0.normalisierterText.isEmpty }.count
        guard beschriftet > 0 else {
            return [befund(slide, L("Die Slide hat keinen Folientitel. Füge genau eine nicht-leere <h2> hinzu – soll er nicht zu sehen sein (z. B. bei einem Zitat), als <h2 class=\"visually-hidden\">."))]
        }
        guard slide.anzahlHauptueberschriften > 1 else { return [] }
        return [befund(slide, L("Die Folie hat mehr als eine <h2>. Empfohlen ist eine pro Folie als Folientitel; weitere Abschnitte lassen sich als <h3> darunter gliedern."), stufe: .zuPruefen)]
    }
}

/// Regel „Überschriftenebenen“: Folien beginnen bei <h2>, Überschriften überspringen keine Ebene (WCAG 1.3.1).
struct UeberschriftenRegel: Regel {
    let id = RegelID.ueberschriften
    var standardStufe: Befund.Stufe { .zuPruefen }

    func pruefe(_ slide: Slide) -> [Befund] {
        let ebenen = HTMLFragment(slide.html).alleElemente.compactMap { element -> Int? in
            guard element.name.count == 2, element.name.first == "h",
                  let ebene = element.name.last?.wholeNumberValue, (1...6).contains(ebene) else { return nil }
            return ebene
        }
        // Die <h1> gehört der Seite im Export (ADR 0035); Folien beginnen bei <h2>.
        if ebenen.contains(1) {
            return [befund(slide, L("Die Slide enthält eine <h1>. Sie gehört der Seite im Export: Nimm <h2> für den Folientitel und <h3> darunter."))]
        }
        var vorherige = 2
        for ebene in ebenen {
            if ebene > vorherige + 1 {
                return [befund(slide,
                    L("Auf eine <h\(String(vorherige))> folgt eine <h\(String(ebene))>. Überschriften dürfen keine Ebene überspringen."))]
            }
            vorherige = ebene
        }
        return []
    }
}

/// Regel „Textalternativen“: Jedes Bild hat ein alt-Attribut – eine Textalternative oder alt="" für rein dekorative Bilder (WCAG 1.1.1).
struct TextalternativeRegel: Regel {
    let id = RegelID.textalternative

    func pruefe(_ slide: Slide) -> [Befund] {
        let fragment = HTMLFragment(slide.html)
        var befunde: [Befund] = []

        for bild in fragment.elemente("img") {
            let quelle = bild.attribut("src").map { " (\($0))" } ?? ""
            guard let alt = bild.attribut("alt") else {
                befunde.append(befund(slide, L("Bild\(quelle) ohne Textalternative. Ergänze ein alt-Attribut.")))
                continue
            }
            // alt="" heißt nach HTML „dekorativ“ (implizite Rolle presentation) – kein Befund.
            // Nur Leerzeichen ist aber kein leeres alt, sondern meist ein Versehen.
            if !alt.isEmpty, alt.normalisiert.isEmpty {
                befunde.append(befund(slide,
                    L("Bild\(quelle) hat eine Textalternative nur aus Leerzeichen. Beschreibe es, oder schreibe alt=\"\" für ein rein dekoratives Bild.")))
            }
        }

        for grafik in fragment.elemente("svg") where !grafik.istAusdruecklichDekorativ {
            let label = grafik.attribut("aria-label")?.normalisiert ?? ""
            let titel = grafik.kinder("title").first?.normalisierterText ?? ""
            if label.isEmpty && titel.isEmpty && grafik.attribut("aria-labelledby") == nil {
                befunde.append(befund(slide,
                    L("SVG-Grafik ohne Textalternative. Ergänze <title> oder aria-label, oder markiere sie mit aria-hidden=\"true\" als dekorativ.")))
            }
        }
        return befunde
    }
}

/// Regel „Sprache“: Das Deck hat eine gültige Sprache; Sprachwechsel in Slides sind gültig ausgezeichnet (WCAG 3.1.1, 3.1.2).
struct SpracheRegel: Regel {
    let id = RegelID.sprache

    func pruefeDeck(_ deck: Deck) -> [Befund] {
        guard !Self.istGueltig(deck.sprache) else { return [] }
        let meldung = deck.sprache.normalisiert.isEmpty
            ? L("Das Deck hat keine Sprache. Lege eine Sprache wie „de“ oder „en“ fest.")
            : L("„\(deck.sprache)“ ist keine gültige Sprachangabe. Verwende z. B. „de“, „en“ oder „de-AT“.")
        return [Befund(regel: id, slideID: nil, meldung: meldung)]
    }

    func pruefe(_ slide: Slide) -> [Befund] {
        HTMLFragment(slide.html).alleElemente
            .compactMap { $0.attribut("lang") }
            .filter { !Self.istGueltig($0) }
            .map { befund(slide, L("„\($0)“ ist keine gültige Sprachangabe im lang-Attribut. Verwende z. B. „en“.")) }
    }

    /// Form einer BCP-47-Sprachangabe: Hauptsprache aus 2–3 Buchstaben, optional weitere Teile.
    static func istGueltig(_ sprache: String) -> Bool {
        sprache.wholeMatch(of: /[A-Za-z]{2,3}(-[A-Za-z0-9]{1,8})*/) != nil
    }
}

/// Regel „Linktexte“: Links haben einen sprechenden Text (WCAG 2.4.4).
struct LinkRegel: Regel {
    let id = RegelID.links
    var standardStufe: Befund.Stufe { .zuPruefen }

    private static let generisch: Set<String> = [
        "hier", "klick hier", "hier klicken", "mehr", "mehr erfahren", "weiter", "weiterlesen", "link",
        "here", "click here", "more", "read more", "learn more", "this",
    ]

    func pruefe(_ slide: Slide) -> [Befund] {
        HTMLFragment(slide.html).elemente("a")
            .filter { $0.attribut("href") != nil }
            .compactMap { link -> Befund? in
                let name = Self.zugaenglicherName(link)
                if name.isEmpty {
                    return befund(slide, L("Link ohne Text. Gib dem Link einen Text, der sein Ziel beschreibt."))
                }
                if Self.generisch.contains(name.lowercased()) {
                    return befund(slide, L("Der Linktext „\(name)“ sagt nichts über das Ziel. Beschreibe, wohin der Link führt."))
                }
                if Self.istURL(name) {
                    return befund(slide, L("Der Linktext ist eine nackte URL. Beschreibe stattdessen, wohin der Link führt."))
                }
                return nil
            }
    }

    /// Vereinfachte Berechnung des zugänglichen Namens: aria-label, sonst Text plus Alt-Texte enthaltener Bilder.
    static func zugaenglicherName(_ link: HTMLElement) -> String {
        if let label = link.attribut("aria-label")?.normalisiert, !label.isEmpty {
            return label
        }
        let bildTexte = link.nachfahren("img").compactMap { $0.attribut("alt") }
        return ([link.text] + bildTexte).joined(separator: " ").normalisiert
    }

    static func istURL(_ text: String) -> Bool {
        let klein = text.lowercased()
        return klein.hasPrefix("http://") || klein.hasPrefix("https://") || klein.hasPrefix("www.")
    }
}

/// Regel „Tabellenköpfe“: Datentabellen haben Kopfzellen (WCAG 1.3.1).
struct TabellenRegel: Regel {
    let id = RegelID.tabellen

    func pruefe(_ slide: Slide) -> [Befund] {
        HTMLFragment(slide.html).elemente("table")
            .filter { !$0.istAusdruecklichDekorativ && $0.nachfahren("th").isEmpty }
            .map { _ in befund(slide, L("Tabelle ohne Kopfzellen. Kennzeichne Spalten- oder Zeilenköpfe mit <th>.")) }
    }
}

/// Regel „Tabellen mit Namen“: Datentabellen haben eine Beschriftung (WCAG 1.3.1). Nur ein Hinweis (ADR 0057).
struct TabellenNamenRegel: Regel {
    let id = RegelID.tabellenNamen
    var standardStufe: Befund.Stufe { .zuPruefen }

    func pruefe(_ slide: Slide) -> [Befund] {
        HTMLFragment(slide.html).elemente("table")
            .filter { tabelle in
                guard !tabelle.istAusdruecklichDekorativ else { return false }
                let caption = tabelle.nachfahren("caption").contains { !$0.normalisierterText.isEmpty }
                let aria = ["aria-label", "aria-labelledby"].contains { !(tabelle.attribut($0) ?? "").normalisiert.isEmpty }
                return !caption && !aria
            }
            .map { tabelle in
                let istDiagramm = (tabelle.attribut("class") ?? "").split(separator: " ").contains { $0.hasPrefix("chart-") }
                return befund(slide, istDiagramm
                    ? L("Diagramm ohne Titel. Setze eine <caption> in die Tabelle, sie ist der Titel des Diagramms.")
                    : L("Tabelle ohne Namen. Setze eine <caption> oder ein aria-label, damit Screenreader sagen, worum es geht."))
            }
    }
}

/// Regel „Bewegung“: Animationen respektieren reduzierte Bewegung (WCAG 2.2.2, 2.3.3).
struct BewegungRegel: Regel {
    let id = RegelID.bewegung
    var standardStufe: Befund.Stufe { .zuPruefen }

    private static var bewegung: Regex<(Substring, Substring, Substring)> {
        /(?i)(^|[\s;{])(animation|transition)\s*:/
    }

    func pruefe(_ slide: Slide) -> [Befund] {
        let fragment = HTMLFragment(slide.html)
        var befunde: [Befund] = []

        if !fragment.elemente("marquee").isEmpty {
            befunde.append(befund(slide, L("Laufschrift (<marquee>) lässt sich nicht anhalten. Verwende statischen Text."), stufe: .verstoss))
        }

        if !fragment.elemente("blink").isEmpty {
            befunde.append(befund(slide, L("Blinkender Text (<blink>) lässt sich nicht anhalten. Verwende statischen Text."), stufe: .verstoss))
        }

        // Bewegung ist ein Hinweis (ADR 0040): Im Vortrag kann das Publikum sie nicht abschalten.
        let css = (fragment.elemente("style").map(\.text) + fragment.alleElemente.compactMap { $0.attribut("style") })
            .joined(separator: "\n")
        if css.contains(Self.bewegung) || css.localizedCaseInsensitiveContains("@keyframes") {
            befunde.append(befund(slide,
                L("Die Folie bewegt sich (animation, transition oder @keyframes). Im Vortrag kann das Publikum die Bewegung nicht abschalten. Beachte: Nichts bewegt sich von selbst länger als 5 Sekunden, nichts blitzt öfter als dreimal pro Sekunde, und was sich bewegt, steht auch ohne Bewegung lesbar da. Im HTML-Export schaltet die App Bewegung ab, wenn das System „Bewegung reduzieren“ meldet.")))
        }
        return befunde
    }
}

/// Regel „Hintergrund“: Der Hintergrund einer Folie ist eine eigene Eigenschaft (ADR 0012). Ein Hintergrundbild geht auf jeder Folie;
/// den Kontrast sichern Kasten oder Schleier (ADR 0015).
/// Bei Farbe und Verlauf muss eine Schriftfarbengruppe des Themes an jeder Stelle reichen.
struct HintergrundRegel: Regel {
    let id = RegelID.hintergrund

    func pruefe(_ slide: Slide) -> [Befund] {
        var befunde: [Befund] = []
        let imHTML = HTMLFragment(slide.html).elemente("img")
            .contains { ($0.attribut("class") ?? "").split(separator: " ").contains("background") }
        if imHTML {
            befunde.append(befund(slide, L("Ein Hintergrundbild gehört nicht ins HTML der Folie: Setze es im Reiter „Hintergrund“ (Agent: Werkzeug hintergrund_setzen) und entferne das <img class=\"background\">."), stufe: .zuPruefen))
        }
        guard let hintergrund = slide.hintergrund else { return befunde }
        if !hintergrund.hatGueltigeFarben {
            befunde.append(befund(slide, L("Der Hintergrund hat eine ungültige Farbe (\(hintergrund.farben.joined(separator: ", "))). Erlaubt sind deckende Farben wie #1b1b1f.")))
        }
        return befunde
    }

    func pruefeDeck(_ deck: Deck) -> [Befund] {
        deck.slides.compactMap { slide in
            guard let h = slide.hintergrund, h.art != .bild, h.hatGueltigeFarben,
                  h.schriftfarben(fuer: deck.theme) == nil else { return nil }
            let wert = h.kontrast(fuer: deck.theme).map { String(format: "%.2f", $0) } ?? "–"
            return befund(slide, h.art == .verlauf
                ? L("Der Text ist auf dem Verlauf womöglich nicht überall lesbar. Prüfe selbst, ob er gut lesbar ist, oder wähle hellere oder dunklere Farben.")
                : L("Auf dem Hintergrund erreicht keine Schriftfarbe des Themes genug Kontrast (bestenfalls \(wert) : 1); nötig sind 4,5 : 1 für Text und 3 : 1 für Überschriften. Wähle eine hellere oder dunklere Farbe."), stufe: h.art == .verlauf ? .zuPruefen : .verstoss)
        }
    }
}

/// Regel „Videos“: Videos genau nach WCAG 2.1 AA (ADR 0014) – Bedienelemente, kein Start mit Ton,
/// mit Ton Untertitel und Angabe zur Audiodeskription, ohne Ton eine Beschreibung.
struct VideoRegel: Regel {
    let id = RegelID.video
    var standardStufe: Befund.Stufe { .zuPruefen }

    func pruefe(_ slide: Slide) -> [Befund] {
        let fragment = HTMLFragment(slide.html)
        let figuren = fragment.elemente("figure")
        var befunde: [Befund] = []
        for video in fragment.elemente("video") {
            let quelle = video.attribut("src").map { " (\($0))" } ?? ""
            let ohneTon = video.attribut("muted") != nil
            if video.attribut("controls") == nil {
                befunde.append(befund(slide, L("Video\(quelle) ohne Bedienelemente. Ergänze controls, damit es sich mit der Tastatur starten und anhalten lässt.")))
            }
            if video.attribut("autoplay") != nil, !ohneTon {
                befunde.append(befund(slide, L("Video\(quelle) startet mit Ton von selbst. Entferne autoplay oder setze muted, wenn es keinen Ton hat.")))
            }
            if ohneTon {
                let bildunterschrift = figuren.contains { figur in
                    figur.nachfahren("video").contains { $0 === video }
                        && figur.kinder("figcaption").contains { !$0.normalisierterText.isEmpty }
                }
                let beschrieben = !(video.attribut("aria-describedby") ?? "").trimmingCharacters(in: .whitespaces).isEmpty
                if !bildunterschrift && !beschrieben {
                    befunde.append(befund(slide, L("Video\(quelle) ohne Ton braucht eine Beschreibung, was zu sehen ist: <figcaption> in einer <figure> oder aria-describedby.")))
                }
            } else {
                let untertitel = video.kinder("track").contains {
                    $0.attribut("kind")?.lowercased() == "captions" && !($0.attribut("src") ?? "").isEmpty
                }
                if !untertitel {
                    befunde.append(befund(slide, L("Video\(quelle) mit Ton braucht Untertitel: <track kind=\"captions\" src=\"medien/….vtt\">. Hat es keinen Ton, setze muted.")))
                }
                if !["not-needed", "included"].contains(video.attribut("data-audio-description") ?? "") {
                    befunde.append(befund(slide, L("Gib für Video\(quelle) an, ob es eine Audiodeskription braucht: data-audio-description=\"not-needed\" (das Bild zeigt nichts, was man nicht hört) oder \"included\" (im Ton enthalten).")))
                }
            }
        }
        return befunde
    }
}

/// Regel „Folienart“: Die Folienart ist eine Eigenschaft der Folie; ihre Hülle gehört nicht ins HTML (ADR 0016).
struct FolienartRegel: Regel {
    let id = RegelID.folienart
    var standardStufe: Befund.Stufe { .zuPruefen }

    func pruefe(_ slide: Slide) -> [Befund] {
        let klassen = Set(HTMLFragment(slide.html).alleElemente.flatMap { ($0.attribut("class") ?? "").split(separator: " ").map(String.init) })
        let gefunden = Folienart.allCases.filter { $0.klasse.map(klassen.contains) ?? false }
        return gefunden.map { art in
            befund(slide, L("Die Folienart „\(art.name)“ steht als Klasse im HTML. Wähle sie als Folienart der Folie und entferne die Hülle (Agent: Werkzeug folienart_setzen)."))
        }
    }
}

/// Regel „Text auf Bild“: Text auf einem unveränderten Hintergrundbild – ohne Abschwächen und ohne Kasten – bekommt immer einen
/// Hinweis, den Kontrast selbst zu prüfen (ADR 0029): Die App sieht nur ein Raster des Bildes, nicht Verläufe, Schatten oder
/// die Stelle, an der der Text steht. Der Hinweis nennt keinen Wert. Die App schaltet nie still um.
struct TextAufBildRegel: Regel {
    let id = RegelID.textAufBild
    var standardStufe: Befund.Stufe { .zuPruefen }

    func pruefeDeck(_ deck: Deck) -> [Befund] {
        deck.slides.compactMap { slide -> Befund? in
            guard deck.textfarbeAufBild(fuer: slide) != nil else { return nil }
            if slide.wirksameFolienart != .standard, slide.titelImKasten { return nil }
            return befund(slide, L("Prüfe selbst, ob der Text auf dem Bild gut lesbar ist: Die App kann das nicht an jeder Stelle sicher beurteilen. Wähle im Zweifel Bild abschwächen, Titel im Kasten oder eine andere Textfarbe auf Bild."))
        }
    }
}

