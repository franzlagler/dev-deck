import Foundation

/// Ein Erfolgskriterium der WCAG 2.1, auf das sich Regeln des Regelwerks stützen.
public struct WCAGKriterium: Equatable, Sendable {
    public let nummer: String
    public let name: String
    /// A, AA oder AAA. Maßstab der App ist AA (EN 301 549); AAA steht nur, wo eine Regel darüber hinausgeht.
    public let stufe: String
    /// Erläuterung des Kriteriums beim W3C (englisch). Die App öffnet den Link nur auf Klick im Browser (ADR 0032).
    public let url: URL

    init(_ nummer: String, _ name: String, _ stufe: String, _ seite: String) {
        self.nummer = nummer
        self.name = name
        self.stufe = stufe
        self.url = URL(string: "https://www.w3.org/WAI/WCAG21/Understanding/\(seite).html")!
    }

    static func kriterium(_ nummer: String) -> WCAGKriterium {
        switch nummer {
        case "1.1.1": WCAGKriterium(nummer, L("Nicht-Text-Inhalt"), "A", "non-text-content")
        case "1.2.1": WCAGKriterium(nummer, L("Nur Audio und nur Video (aufgezeichnet)"), "A", "audio-only-and-video-only-prerecorded")
        case "1.2.2": WCAGKriterium(nummer, L("Untertitel (aufgezeichnet)"), "A", "captions-prerecorded")
        case "1.2.5": WCAGKriterium(nummer, L("Audiodeskription (aufgezeichnet)"), "AA", "audio-description-prerecorded")
        case "1.3.1": WCAGKriterium(nummer, L("Info und Beziehungen"), "A", "info-and-relationships")
        case "1.3.2": WCAGKriterium(nummer, L("Bedeutungstragende Reihenfolge"), "A", "meaningful-sequence")
        case "1.3.3": WCAGKriterium(nummer, L("Sensorische Eigenschaften"), "A", "sensory-characteristics")
        case "1.4.1": WCAGKriterium(nummer, L("Benutzung von Farbe"), "A", "use-of-color")
        case "1.4.2": WCAGKriterium(nummer, L("Audiosteuerung"), "A", "audio-control")
        case "1.4.3": WCAGKriterium(nummer, L("Kontrast (Minimum)"), "AA", "contrast-minimum")
        case "1.4.5": WCAGKriterium(nummer, L("Schriftbilder"), "AA", "images-of-text")
        case "1.4.11": WCAGKriterium(nummer, L("Kontrast von Nicht-Text-Inhalten"), "AA", "non-text-contrast")
        case "2.1.1": WCAGKriterium(nummer, L("Tastatur"), "A", "keyboard")
        case "2.2.2": WCAGKriterium(nummer, L("Pausieren, Beenden, Ausblenden"), "A", "pause-stop-hide")
        case "2.3.1": WCAGKriterium(nummer, L("Grenzwert für drei Blitze oder darunter"), "A", "three-flashes-or-below-threshold")
        case "2.3.3": WCAGKriterium(nummer, L("Animation durch Interaktion"), "AAA", "animation-from-interactions")
        case "2.4.2": WCAGKriterium(nummer, L("Seite mit Titel"), "A", "page-titled")
        case "2.4.4": WCAGKriterium(nummer, L("Zweck von Links (im Kontext)"), "A", "link-purpose-in-context")
        case "2.4.6": WCAGKriterium(nummer, L("Überschriften und Beschriftungen"), "AA", "headings-and-labels")
        case "3.1.1": WCAGKriterium(nummer, L("Sprache der Seite"), "A", "language-of-page")
        case "3.1.2": WCAGKriterium(nummer, L("Sprache von Teilen"), "AA", "language-of-parts")
        default: preconditionFailure("Kriterium \(nummer) fehlt")
        }
    }
}

/// Thema einer Regel: so gruppiert die Regelseite (ADR 0034).
public enum RegelGruppe: String, CaseIterable, Sendable {
    case struktur, bilderUndMedien, farbeUndKontrast, spracheUndLinks

    public var name: String {
        let name = switch self {
        case .struktur: "Struktur"
        case .bilderUndMedien: "Bilder und Medien"
        case .farbeUndKontrast: "Farbe und Kontrast"
        case .spracheUndLinks: "Sprache und Links"
        }
        return Lokalisierung.anzeige(name)
    }

    public var symbol: String {
        switch self {
        case .struktur: "doc.text"
        case .bilderUndMedien: "photo.on.rectangle"
        case .farbeUndKontrast: "circle.lefthalf.filled"
        case .spracheUndLinks: "globe"
        }
    }
}

/// Wie weit die App eine Regel selbst prüft (ADR 0034). Nicht dasselbe wie die Stufe eines Befunds.
public enum Pruefart: String, Sendable {
    /// Die App prüft vollständig und erzeugt Befunde.
    case automatisch
    /// Die App prüft einen Teil; der Rest liegt beim Nutzer.
    case teilweise
    /// Kein Befund: Die Regel steht als Anleitung da.
    case selbst

    public var name: String {
        let name = switch self {
        case .automatisch: "Automatisch geprüft"
        case .teilweise: "Teilweise geprüft"
        case .selbst: "Selbst prüfen"
        }
        return Lokalisierung.anzeige(name)
    }
}

/// Eine Regel in Worten für Nutzer: was geprüft wird, wie man einen Befund behebt und welche WCAG-Kriterien dahinterstehen.
public struct RegelInfo: Sendable {
    /// Stabil, auch wenn sich die Nummer verschiebt; steht im JSON für den Agent.
    public let kennung: String
    /// Die Prüfung im Regelwerk; `nil` bei Regeln zum Selbstprüfen.
    public let id: RegelID?
    /// SF Symbol der Regel in der Liste (wie die Gruppen der Klassen-Referenz).
    public let symbol: String
    public let gruppe: RegelGruppe
    public let pruefart: Pruefart
    public let titel: String
    public let pruefung: String
    public let behebung: String
    /// Stufen der Befunde dieser Regel (ADR 0031); leer bei Regeln zum Selbstprüfen.
    public let stufen: [Befund.Stufe]
    /// Leer bei Regeln, die die App selbst vorgibt (z. B. die Folienart).
    public let kriterien: [WCAGKriterium]
}

/// Alle Regeln für Nutzer, nach Themen geordnet. Regeln haben keine Nummern, sondern Titel und eine stabile Kennung (ADR 0034).
public enum Regelkatalog {
    /// Die Regeln, die Nutzer auf der Regelseite und der Agent in `regeln_lesen` sehen.
    public static var alle: [RegelInfo] { infos(eintraege().filter { !$0.intern }) }

    /// Ob die Regel auf der Regelseite steht. Befunde der anderen verweisen nicht dorthin.
    public static func istGelistet(_ id: RegelID) -> Bool { alle.contains { $0.kennung == id.rawValue } }

    private static func infos(_ eintraege: [Eintrag]) -> [RegelInfo] {
        eintraege.map { e in
            RegelInfo(kennung: e.kennung, id: e.id, symbol: symbole[e.kennung] ?? "checklist", gruppe: e.gruppe, pruefart: e.pruefart,
                      titel: e.titel, pruefung: e.pruefung, behebung: e.behebung, stufen: e.stufen,
                      kriterien: e.kriterien.map(WCAGKriterium.kriterium))
        }
    }

    private static let symbole: [String: String] = [
        "folientitel": "textformat", "ueberschriften": "list.bullet.indent", "absaetze": "paragraphsign",
        "bausteine": "square.stack.3d.up", "tabellen": "tablecells", "tabellen-namen": "tablecells.badge.ellipsis", "leere-elemente": "rectangle.dashed", "diagramme": "chart.bar", "leere-ueberschriften": "textformat.size",
        "lesereihenfolge": "arrow.up.arrow.down", "beschreibende-titel": "text.badge.checkmark",
        "textalternative": "photo", "alternativtext-qualitaet": "text.below.photo",
        "diagramm-langbeschreibung": "chart.bar.doc.horizontal", "bilder-mit-text": "textformat.abc", "video": "video",
        "kontrast": "circle.lefthalf.filled", "token-farben": "paintpalette", "hintergrund": "photo.artframe",
        "text-auf-bild": "circle.lefthalf.striped.horizontal", "farbe-nicht-allein": "drop", "sprache": "globe",
        "links": "link", "bewegung": "figure.run", "blitzen": "bolt",
        "folienart": "rectangle.3.group", "datenvisualisierung": "chart.bar.xaxis",
    ]

    /// Auch die internen Regeln, damit jeder Befund seinen Titel hat.
    public static func info(kennung: String) -> RegelInfo? {
        infos(eintraege()).first { $0.kennung == kennung }
    }

    private struct Eintrag {
        let kennung: String, id: RegelID?, gruppe: RegelGruppe, pruefart: Pruefart
        let titel: String, pruefung: String, behebung: String, stufen: [Befund.Stufe], kriterien: [String]
        /// Prüft die App, steht aber nicht auf der Regelseite.
        var intern = false
    }

    private static func geprueft(_ id: RegelID, _ gruppe: RegelGruppe, _ titel: String, _ pruefung: String,
                                 _ behebung: String, _ kriterien: [String],
                                 stufen: [Befund.Stufe] = [.verstoss], art: Pruefart = .automatisch) -> Eintrag {
        Eintrag(kennung: id.rawValue, id: id, gruppe: gruppe, pruefart: art, titel: titel, pruefung: pruefung,
                behebung: behebung, stufen: stufen, kriterien: kriterien)
    }

    /// Die App prüft nur einen Teil der Regel.
    private static func teilweise(_ id: RegelID, _ gruppe: RegelGruppe, _ titel: String, _ pruefung: String,
                                  _ behebung: String, _ kriterien: [String],
                                  stufen: [Befund.Stufe] = [.verstoss]) -> Eintrag {
        geprueft(id, gruppe, titel, pruefung, behebung, kriterien, stufen: stufen, art: .teilweise)
    }

    private static func selbst(_ kennung: String, _ gruppe: RegelGruppe, _ titel: String, _ pruefung: String,
                               _ behebung: String, _ kriterien: [String]) -> Eintrag {
        Eintrag(kennung: kennung, id: nil, gruppe: gruppe, pruefart: .selbst, titel: titel, pruefung: pruefung,
                behebung: behebung, stufen: [], kriterien: kriterien)
    }

    // Die Reihenfolge hier ist die Reihenfolge und Nummerierung auf der Regelseite.
    private static func eintraege() -> [Eintrag] { [
        // Struktur
        geprueft(.folientitel, .struktur, L("Folientitel"),
                 L("Jede Folie hat genau eine nicht leere <h2> als Titel. Fehlt sie, ist das ein Verstoß. Mehrere <h2> auf einer Folie verstoßen nicht gegen WCAG, sind aber semantisch nicht korrekt; darum gibt es dafür nur einen Hinweis."),
                 L("Setze genau eine <h2> mit dem Titel, weitere Abschnitte als <h3>. Soll er nicht zu sehen sein, nimm <h2 class=\"visually-hidden\">."), ["2.4.6", "1.3.1"], stufen: [.verstoss, .zuPruefen]),
        geprueft(.ueberschriften, .struktur, L("Überschriftenebenen"),
                 L("Überschriften überspringen keine Ebene: Auf <h2> folgt <h3>, nicht <h4>. Eine <h1> steht nie in einer Folie, sie wird im Export separat festgelegt. Sprünge verbietet WCAG nicht ausdrücklich, sie erschweren aber die Navigation mit dem Screenreader erheblich; darum gibt es dafür einen Hinweis."),
                 L("Ergänze die fehlende Ebene oder wähle eine niedrigere. Nimm statt einer <h1> eine <h2> für den Titel oder eine <h3> darunter."), ["1.3.1"], stufen: [.zuPruefen]),
        teilweise(.absaetze, .struktur, L("Absätze und Listen"),
                 L("Jeder Absatz gehört in ein eigenes <p>; nur so erkennen Screenreader die Struktur. Die App meldet Text, der direkt in einem <div> oder <span> steht, und Absätze, die mit <br><br> getrennt sind. Weil sie nicht erkennen kann, ob es wirklich Absätze sind, ist das nur ein Hinweis. Aufzählungen gehören in eine <ul> oder <ol>; ob das stimmt, prüfst du selbst."),
                 L("Setze den Text in ein <p> und trenne Absätze nicht mit <br><br>. Mache aus Aufzählungen eine echte Liste."), ["1.3.1"], stufen: [.zuPruefen]),
        geprueft(.tabellen, .struktur, L("Tabellenköpfe"),
                 L("Jede Tabelle und jedes Element, das auf einer Tabelle beruht (Matrix, Vergleich, Diagramm), braucht Kopfzellen (<th>), damit Screenreader Zeilen und Spalten zuordnen können. Die App prüft, ob es Kopfzellen gibt, nicht, ob sie richtig zugeordnet sind."),
                 L("Kennzeichne Spalten- oder Zeilenköpfe mit <th>."), ["1.3.1"]),
        geprueft(.tabellenNamen, .struktur, L("Tabellen mit Namen"),
                 L("Jede Tabelle und jedes Element, das auf einer Tabelle beruht, hat einen Namen: eine <caption> mit Text, ein aria-label oder ein aria-labelledby. Bei einem Diagramm ist die <caption> sein Titel. Ob der Name aussagekräftig ist, kann die App nicht beurteilen; fehlt er, ist das ein Hinweis."),
                 L("Setze eine <caption> als erstes Kind der Tabelle."), ["1.3.1"], stufen: [.zuPruefen]),
        geprueft(.leereUeberschriften, .struktur, L("Leere Überschriften"),
                 L("Jede Überschrift (<h2> bis <h6>) enthält Text oder ein Bild mit Alternativtext. Auch eine leere Überschrift erscheint für Screenreader in der Überschriftennavigation, ohne dass sich ihr Zweck erschließt."),
                 L("Fülle die Überschrift oder entferne sie."), ["1.3.1", "2.4.6"]),
        geprueft(.leereElemente, .struktur, L("Leere Absätze"),
                 L("Jeder Absatz enthält Text oder ein Bild. Absatzelemente werden nicht für visuelle Abstände verwendet. Das ist kein expliziter Verstoß gegen WCAG, aber eine Empfehlung der Barrierefreiheit (Best Practice)."),
                 L("Entferne den leeren Absatz. Für Abstand sorgen die Klassen und Abstände des Themes."), ["1.3.1"], stufen: [.zuPruefen]),
        selbst("datenvisualisierung", .struktur, L("Datenvisualisierungen als Tabelle"),
                 L("Datenvisualisierungen (Diagramm, Matrix, Vergleich) lassen sich semantisch am besten als Tabellen darstellen; die Klasse legt dann nur die Darstellung fest. So bleiben die Daten für Screenreader eine Struktur. Das ist kein WCAG-Erfordernis, aber eine Empfehlung der Barrierefreiheit (Best Practice)."),
                 L("Schreibe die Daten als Tabelle mit <caption> und Kopfzellen und wähle die Darstellung mit einer Klasse, zum Beispiel chart-bar oder matrix."), ["1.3.1"]),
        teilweise(.lesereihenfolge, .struktur, L("Lesereihenfolge"),
                 L("Die Reihenfolge im HTML ist die Lesereihenfolge. Die App meldet CSS, das Inhalte optisch verschiebt, zum Beispiel position: absolute oder order; ob die Reihenfolge dann noch stimmt, kann sie nicht beurteilen, darum gibt es dafür einen Hinweis. Die Klassen push-… ändern nur die Optik, die Reihenfolge im HTML bleibt die Lesereihenfolge."),
                 L("Schreibe das HTML in der Reihenfolge, in der man lesen soll, und verschiebe nichts per CSS."), ["1.3.2"], stufen: [.zuPruefen]),
        selbst("beschreibende-titel", .struktur, L("Beschreibende Titel"),
               L("Der Folientitel sagt, worum es auf der Folie geht. Wer mit dem Screenreader durch die Folien navigiert, entscheidet am Titel, ob er weiterliest."),
               L("Formuliere den Titel als Aussage oder Thema, zum Beispiel „Weniger Callbacks mit async/await“ statt „Folie 3“ oder „Weiter“."), ["2.4.6"]),
        // Bilder und Medien
        geprueft(.textalternative, .bilderUndMedien, L("Textalternativen"),
                 L("Jedes Bild hat ein alt-Attribut mit einer Beschreibung; ein rein dekoratives Bild hat alt=\"\". Eine SVG-Grafik hat <title>, aria-label oder aria-labelledby oder ist mit aria-hidden=\"true\" als dekorativ markiert."),
                 L("Ergänze bei einem Bild eine Beschreibung im alt-Attribut, bei einer SVG-Grafik einen <title> oder aria-label. Ist es nur Dekoration, setze alt=\"\" bzw. aria-hidden=\"true\"."), ["1.1.1"]),
        teilweise(.alternativtextQualitaet, .bilderUndMedien, L("Gute Alternativtexte"),
                 L("Ein guter Alternativtext beschreibt, was das Bild zeigt und wozu es da ist. Die App meldet einen Text, der mit einer Floskel wie „Bild von“ beginnt, ein Dateiname ist oder länger als 125 Zeichen ist; Längeres gehört in eine Langbeschreibung. Ob der Text das Bild wirklich gut beschreibt, kann sie nicht beurteilen, darum gibt es dafür einen Hinweis."),
                 L("Schreibe kurz, was das Bild zeigt und wozu es da ist, ohne „Bild von“ davor."), ["1.1.1"], stufen: [.zuPruefen]),
        selbst("diagramm-langbeschreibung", .bilderUndMedien, L("Komplexe Bilder"),
               L("Ein Bild mit viel Information, etwa eine Infografik, ein Schema oder ein Diagramm als Bild, braucht neben dem kurzen Alternativtext eine ausführliche Beschreibung in Worten, die seinen Inhalt vollständig wiedergibt."),
               L("Beschreibe die Aussage des Bildes, seine Teile und die wichtigsten Werte als Text, zum Beispiel in der Bildunterschrift (<figcaption>) oder im Text der Folie."), ["1.1.1"]),
        selbst("bilder-mit-text", .bilderUndMedien, L("Text als Text, nicht als Bild"),
               L("Text steht als Text auf der Folie, nicht in einem Bild: Er lässt sich dann vergrößern, kopieren und vorlesen. Das gilt besonders für Code, der als Code-Block statt als Screenshot eingefügt wird. Ausnahme sind Logos."),
               L("Schreibe den Text ins HTML und Code in einen Code-Block."), ["1.4.5"]),
        geprueft(.video, .bilderUndMedien, L("Videos"),
                 L("Jedes Video hat Bedienelemente (controls) und startet nicht von selbst mit Ton. Mit Ton braucht es Untertitel (<track kind=\"captions\">) und die Angabe, ob eine Audiodeskription nötig ist (data-audio-description): eine Beschreibung dessen, was nur zu sehen ist. Ohne Ton (muted) braucht es eine Beschreibung in einer <figcaption> oder mit aria-describedby. Ob Untertitel und Beschreibung zum Video passen, kann die App nicht beurteilen, darum gibt es dafür einen Hinweis."),
                 L("Ergänze controls, Untertitel oder die Beschreibung, so wie es der Befund nennt."), ["2.1.1", "1.4.2", "1.2.2", "1.2.1", "1.2.5"], stufen: [.zuPruefen]),
        // Farbe und Kontrast
        geprueft(.kontrast, .farbeUndKontrast, L("Kontrast im Theme"),
                 L("Die Farben des Themes halten die Mindestkontraste ein: 4,5 : 1 für Text, 3 : 1 für große Schrift wie Überschriften und für Rahmen, Pfeile, Linien und Diagrammfarben. Geprüft werden alle Farbpaare des Themes, zum Beispiel Text auf Hintergrund, Links, Akzent und Callouts. Farben, die eine Folie selbst setzt, kennt diese Regel nicht."),
                 L("Wähle im Theme-Editor eine hellere oder dunklere Farbe. Der Editor zeigt den Kontrast jedes Paares an."), ["1.4.3", "1.4.11"]),
        geprueft(.tokenFarben, .farbeUndKontrast, L("Farben aus dem Theme"),
                 L("Farben in der Folie kommen aus den Tokens des Themes, weil die App nur dort den Kontrast sichert. Eine feste Farbe, zum Beispiel #…, rgb() oder ein Farbname, im style-Attribut, in einem <style>-Block oder in SVG kann sie nicht prüfen; darum gibt es dafür einen Hinweis."),
                 L("Nimm Klassen wie muted oder box, <mark> zum Hervorheben oder var(--color-…). Bleibt die feste Farbe, prüfe den Kontrast selbst (4,5 : 1 für Text)."), ["1.4.3"], stufen: [.zuPruefen]),
        geprueft(.hintergrund, .farbeUndKontrast, L("Hintergrund"),
                 L("Der Text auf dem Hintergrund einer Folie muss an allen Stellen lesbar bleiben (4,5 : 1, für Überschriften 3 : 1)."),
                 L("Setze den Hintergrund im Reiter „Hintergrund“ und wähle hellere oder dunklere Farben, bei einem Bild Abschwächen, Titel im Kasten oder eine andere Textfarbe auf Bild."), ["1.4.3"], stufen: [.verstoss, .zuPruefen]),
        intern(teilweise(.textAufBild, .farbeUndKontrast, L("Text auf Bild"),
                 L("Ein Hintergrundbild ohne Abschwächen und ohne Kasten bekommt immer einen Hinweis, den Kontrast des Textes selbst zu prüfen. Der Hinweis nennt keinen Wert."),
                 L("Wähle Bild abschwächen, Titel im Kasten oder eine andere Textfarbe auf Bild."), ["1.4.3"], stufen: [.zuPruefen])),
        selbst("farbe-nicht-allein", .farbeUndKontrast, L("Farbe und Lage nicht als einziges Mittel"),
               L("Informationen, Anweisungen und Verweise hängen nicht nur an Farbe, Form oder Lage („siehe die rote Spalte“, „im Kasten rechts“). Callouts und Diagramme der App haben dafür ein zweites Merkmal, ein Symbol oder die Beschriftung der Werte."),
               L("Nenne den Namen oder den Inhalt statt Farbe oder Lage und ergänze zur Farbe Text, ein Symbol oder ein Muster."), ["1.3.3", "1.4.1"]),
        // Sprache und Links
        geprueft(.sprache, .spracheUndLinks, L("Sprache"),
                 L("Das Deck hat eine gültige Sprache, damit Screenreader die richtige Aussprache wählen. Fremdsprachige Passagen haben ein gültiges lang-Attribut."),
                 L("Wähle die Sprache beim HTML-Export. Setze um jeden fremdsprachigen Ausdruck ein <span lang=\"en\">."), ["3.1.1", "3.1.2"]),
        geprueft(.links, .spracheUndLinks, L("Linktexte"),
                 L("Ein guter Linktext beschreibt sein Ziel, allein oder im Zusammenhang mit dem umgebenden Satz. „hier“, „mehr“ und nackte URLs werden nicht empfohlen. Ein Link ohne Text ist für Screenreader nicht erkennbar."),
                 L("Schreibe, wohin der Link führt, zum Beispiel „Zur WCAG-Spezifikation“ statt „hier“."), ["2.4.4"], stufen: [.zuPruefen]),
        // Bewegung
        intern(geprueft(.bewegung, .struktur, L("Bewegung"),
                 L("Eine Folie mit animation, transition oder @keyframes bekommt einen Hinweis: Im Vortrag kann das Publikum die Bewegung nicht abschalten. Nichts bewegt sich von selbst länger als 5 Sekunden, nichts blitzt öfter als dreimal pro Sekunde, und was sich bewegt, steht auch ohne Bewegung lesbar da. Laufschrift (<marquee>) und <blink> sind ein Verstoß. Im HTML-Export schaltet die App Bewegung ab, wenn das System „Bewegung reduzieren“ meldet."),
                 L("Halte die Bewegung kurz und ruhig oder nimm statischen Text."), ["2.2.2", "2.3.3"], stufen: [.verstoss, .zuPruefen])),
        intern(selbst("blitzen", .struktur, L("Nichts blitzt"),
               L("Nichts blitzt öfter als dreimal pro Sekunde, auch nicht in Videos oder GIFs."),
               L("Entferne schnelle Hell-Dunkel-Wechsel."), ["2.3.1"])),
        // Intern, nicht auf der Regelseite (ADR 0038): Bewegung (das Theme hat noch kein Konzept dafür), Aufbau der App und Diagramme (eine Grenze der Darstellung, keine Frage der Barrierefreiheit: Die Tabelle bleibt)
        intern(geprueft(.diagramme, .struktur, L("Diagramme"),
                 L("Die Tabelle hinter einem Diagramm lässt sich nicht zeichnen und bleibt deshalb als Tabelle sichtbar. Jede Zelle braucht eine Zahl; ein Donut verträgt keine negativen Werte und höchstens sechs Teile, und bei mehr als 24 Werten können sich Beschriftungen überdecken."),
                 L("Gib jeder Zelle eine Zahl, fasse kleine Teile zusammen und zeige weniger Werte, wenn sich Beschriftungen überdecken."), [], stufen: [.zuPruefen])),
intern(teilweise(.bausteine, .struktur, L("Bausteine passend verwenden"),
                 L("Ablauf (flow-horizontal, flow-vertical), Zyklus (cycle) und Pyramide (pyramid) sind geordnete Listen <ol>, eine Hierarchie (hierarchy) enthält verschachtelte Listen. Ob die Reihenfolge wirklich zählt, prüfst du selbst: <ol> für Reihenfolgen, sonst <ul>."),
                 L("Nimm <ol class=\"flow-horizontal\"> für Schritte, <ul class=\"group-horizontal\"> für Gruppen ohne Reihenfolge und eine verschachtelte Liste für <ul class=\"hierarchy\">."), ["1.3.1"], stufen: [.zuPruefen])),
        intern(geprueft(.folienart, .struktur, L("Folienart"),
                 L("Die Folienart ist eine Eigenschaft der Folie. Ihre Hülle, die Klasse im HTML, steht nicht im HTML der Folie."),
                 L("Wähle die Folienart in den Folieneinstellungen und entferne die Klasse aus dem HTML."), [], stufen: [.zuPruefen])),
    ] }

    private static func intern(_ eintrag: Eintrag) -> Eintrag {
        var e = eintrag
        e.intern = true
        return e
    }
}

extension RegelID {
    public var info: RegelInfo { Regelkatalog.info(kennung: rawValue)! }
}
