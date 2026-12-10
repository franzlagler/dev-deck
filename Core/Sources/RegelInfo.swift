import Foundation

/// A WCAG 2.1 success criterion that rules of the Regelwerk are based on.
public struct WCAGCriterion: Equatable, Sendable {
    public let number: String
    public let name: String
    /// A, AA or AAA. The app's benchmark is AA (EN 301 549); AAA appears only where a rule goes beyond that.
    public let step: String
    /// Explanation of the criterion at the W3C (in English). The app opens the link in the browser only on click (ADR 0032).
    public let url: URL

    init(_ number: String, _ name: String, _ step: String, _ page: String) {
        self.number = number
        self.name = name
        self.step = step
        self.url = URL(string: "https://www.w3.org/WAI/WCAG21/Understanding/\(page).html")!
    }

    static func criterion(_ number: String) -> WCAGCriterion {
        switch number {
        case "1.1.1": WCAGCriterion(number, L("Nicht-Text-Inhalt"), "A", "non-text-content")
        case "1.2.1": WCAGCriterion(number, L("Nur Audio und nur Video (aufgezeichnet)"), "A", "audio-only-and-video-only-prerecorded")
        case "1.2.2": WCAGCriterion(number, L("Untertitel (aufgezeichnet)"), "A", "captions-prerecorded")
        case "1.2.5": WCAGCriterion(number, L("Audiodeskription (aufgezeichnet)"), "AA", "audio-description-prerecorded")
        case "1.3.1": WCAGCriterion(number, L("Info und Beziehungen"), "A", "info-and-relationships")
        case "1.3.2": WCAGCriterion(number, L("Bedeutungstragende Reihenfolge"), "A", "meaningful-sequence")
        case "1.3.3": WCAGCriterion(number, L("Sensorische Eigenschaften"), "A", "sensory-characteristics")
        case "1.4.1": WCAGCriterion(number, L("Benutzung von Farbe"), "A", "use-of-color")
        case "1.4.2": WCAGCriterion(number, L("Audiosteuerung"), "A", "audio-control")
        case "1.4.3": WCAGCriterion(number, L("Kontrast (Minimum)"), "AA", "contrast-minimum")
        case "1.4.5": WCAGCriterion(number, L("Schriftbilder"), "AA", "images-of-text")
        case "1.4.11": WCAGCriterion(number, L("Kontrast von Nicht-Text-Inhalten"), "AA", "non-text-contrast")
        case "2.1.1": WCAGCriterion(number, L("Tastatur"), "A", "keyboard")
        case "2.2.2": WCAGCriterion(number, L("Pausieren, Beenden, Ausblenden"), "A", "pause-stop-hide")
        case "2.3.1": WCAGCriterion(number, L("Grenzwert für drei Blitze oder darunter"), "A", "three-flashes-or-below-threshold")
        case "2.3.3": WCAGCriterion(number, L("Animation durch Interaktion"), "AAA", "animation-from-interactions")
        case "2.4.2": WCAGCriterion(number, L("Seite mit Titel"), "A", "page-titled")
        case "2.4.4": WCAGCriterion(number, L("Zweck von Links (im Kontext)"), "A", "link-purpose-in-context")
        case "2.4.6": WCAGCriterion(number, L("Überschriften und Beschriftungen"), "AA", "headings-and-labels")
        case "3.1.1": WCAGCriterion(number, L("Sprache der Seite"), "A", "language-of-page")
        case "3.1.2": WCAGCriterion(number, L("Sprache von Teilen"), "AA", "language-of-parts")
        default: preconditionFailure("Kriterium \(number) fehlt")
        }
    }
}

/// Topic of a rule: how the rules page groups it (ADR 0034).
public enum RuleGroup: String, CaseIterable, Sendable {
    case structure, imagesAndMedia, colorAndContrast, languageAndLinks

    public var name: String {
        let name = switch self {
        case .structure: "Struktur"
        case .imagesAndMedia: "Bilder und Medien"
        case .colorAndContrast: "Farbe und Kontrast"
        case .languageAndLinks: "Sprache und Links"
        }
        return Localization.display(name)
    }

    public var symbol: String {
        switch self {
        case .structure: "doc.text"
        case .imagesAndMedia: "photo.on.rectangle"
        case .colorAndContrast: "circle.lefthalf.filled"
        case .languageAndLinks: "globe"
        }
    }
}

/// How far the app checks a rule itself (ADR 0034). Not the same as the level of a Befund.
public enum CheckType: String, Sendable {
    /// The app checks fully and produces Befunde.
    case automatically
    /// The app checks part of it; the rest is up to the user.
    case partially
    /// No Befund: the rule is there as guidance.
    case themselves

    public var name: String {
        let name = switch self {
        case .automatically: "Automatisch geprüft"
        case .partially: "Teilweise geprüft"
        case .themselves: "Selbst prüfen"
        }
        return Localization.display(name)
    }
}

/// A rule in words for users: what is checked, how to fix a Befund, and which WCAG criteria stand behind it.
public struct RuleInfo: Sendable {
    /// Stable even if the number shifts; appears in the JSON for the agent.
    public let identifier: String
    /// The check in the Regelwerk; `nil` for rules for self-checking.
    public let id: RuleID?
    /// SF Symbol of the rule in the list (like the groups of the class reference).
    public let symbol: String
    public let group: RuleGroup
    public let checkType: CheckType
    public let title: String
    public let check: String
    public let fix: String
    /// Levels of this rule's Befunde (ADR 0031); empty for rules for self-checking.
    public let steps: [Finding.Step]
    /// Empty for rules the app specifies itself (e.g. the Folienart).
    public let criteria: [WCAGCriterion]
}

/// All rules for users, ordered by topic. Rules have no numbers, but titles and a stable identifier (ADR 0034).
public enum RuleCatalog {
    /// The rules that users see on the rules page and the agent sees in `regeln_lesen`.
    public static var all: [RuleInfo] { info(entries().filter { !$0.`internal` }) }

    /// Whether the rule appears on the rules page. Befunde of the others do not link there.
    public static func isListed(_ id: RuleID) -> Bool { all.contains { $0.identifier == id.rawValue } }

    private static func info(_ entries: [Entry]) -> [RuleInfo] {
        entries.map { e in
            RuleInfo(identifier: e.identifier, id: e.id, symbol: symbols[e.identifier] ?? "checklist", group: e.group, checkType: e.checkType,
                      title: e.title, check: e.check, fix: e.fix, steps: e.steps,
                      criteria: e.criteria.map(WCAGCriterion.criterion))
        }
    }

    private static let symbols: [String: String] = [
        "slideTitle": "textformat", "headings": "list.bullet.indent", "paragraphs": "paragraphsign",
        "buildingBlocks": "square.stack.3d.up", "tables": "tablecells", "tables-names": "tablecells.badge.ellipsis", "empty-elements": "rectangle.dashed", "charts": "chart.bar", "empty-headings": "textformat.size",
        "readingOrder": "arrow.up.arrow.down", "beschreibende-title": "text.badge.checkmark",
        "textAlternative": "photo", "text-alternative-quality": "text.below.photo",
        "chart-langbeschreibung": "chart.bar.doc.horizontal", "images-with-text": "textformat.abc", "video": "video",
        "contrast": "circle.lefthalf.filled", "token-colors": "paintpalette", "background": "photo.artframe",
        "text-on-image": "circle.lefthalf.striped.horizontal", "color-not-allein": "drop", "language": "globe",
        "links": "link", "motion": "figure.run", "blitzen": "bolt",
        "slideType": "rectangle.3.group", "datenvisualisierung": "chart.bar.xaxis",
    ]

    /// Also the internal rules, so that every Befund has its title.
    public static func info(identifier: String) -> RuleInfo? {
        info(entries()).first { $0.identifier == identifier }
    }

    private struct Entry {
        let identifier: String, id: RuleID?, group: RuleGroup, checkType: CheckType
        let title: String, check: String, fix: String, steps: [Finding.Step], criteria: [String]
        /// Checked by the app, but not on the rules page.
        var `internal` = false
    }

    private static func checked(_ id: RuleID, _ group: RuleGroup, _ title: String, _ check: String,
                                 _ fix: String, _ criteria: [String],
                                 steps: [Finding.Step] = [.violation], kind: CheckType = .automatically) -> Entry {
        Entry(identifier: id.rawValue, id: id, group: group, checkType: kind, title: title, check: check,
                fix: fix, steps: steps, criteria: criteria)
    }

    /// The app checks only part of the rule.
    private static func partially(_ id: RuleID, _ group: RuleGroup, _ title: String, _ check: String,
                                  _ fix: String, _ criteria: [String],
                                  steps: [Finding.Step] = [.violation]) -> Entry {
        checked(id, group, title, check, fix, criteria, steps: steps, kind: .partially)
    }

    private static func themselves(_ identifier: String, _ group: RuleGroup, _ title: String, _ check: String,
                               _ fix: String, _ criteria: [String]) -> Entry {
        Entry(identifier: identifier, id: nil, group: group, checkType: .themselves, title: title, check: check,
                fix: fix, steps: [], criteria: criteria)
    }

    // The order here is the order and numbering on the rules page.
    private static func entries() -> [Entry] { [
        // Structure
        checked(.slideTitle, .structure, L("Folientitel"),
                 L("Jede Folie hat genau eine nicht leere <h2> als Titel. Fehlt sie, ist das ein Verstoß. Mehrere <h2> auf einer Folie verstoßen nicht gegen WCAG, sind aber semantisch nicht korrekt; darum gibt es dafür nur einen Hinweis."),
                 L("Setze genau eine <h2> mit dem Titel, weitere Abschnitte als <h3>. Soll er nicht zu sehen sein, nimm <h2 class=\"visually-hidden\">."), ["2.4.6", "1.3.1"], steps: [.violation, .toCheck]),
        checked(.headings, .structure, L("Überschriftenebenen"),
                 L("Überschriften überspringen keine Ebene: Auf <h2> folgt <h3>, nicht <h4>. Eine <h1> steht nie in einer Folie, sie wird im Export separat festgelegt. Sprünge verbietet WCAG nicht ausdrücklich, sie erschweren aber die Navigation mit dem Screenreader erheblich; darum gibt es dafür einen Hinweis."),
                 L("Ergänze die fehlende Ebene oder wähle eine niedrigere. Nimm statt einer <h1> eine <h2> für den Titel oder eine <h3> darunter."), ["1.3.1"], steps: [.toCheck]),
        partially(.paragraphs, .structure, L("Absätze und Listen"),
                 L("Jeder Absatz gehört in ein eigenes <p>; nur so erkennen Screenreader die Struktur. Die App meldet Text, der direkt in einem <div> oder <span> steht, und Absätze, die mit <br><br> getrennt sind. Weil sie nicht erkennen kann, ob es wirklich Absätze sind, ist das nur ein Hinweis. Aufzählungen gehören in eine <ul> oder <ol>; ob das stimmt, prüfst du selbst."),
                 L("Setze den Text in ein <p> und trenne Absätze nicht mit <br><br>. Mache aus Aufzählungen eine echte Liste."), ["1.3.1"], steps: [.toCheck]),
        checked(.tables, .structure, L("Tabellenköpfe"),
                 L("Jede Tabelle und jedes Element, das auf einer Tabelle beruht (Matrix, Vergleich, Diagramm), braucht Kopfzellen (<th>), damit Screenreader Zeilen und Spalten zuordnen können. Die App prüft, ob es Kopfzellen gibt, nicht, ob sie richtig zugeordnet sind."),
                 L("Kennzeichne Spalten- oder Zeilenköpfe mit <th>."), ["1.3.1"]),
        checked(.tablesNames, .structure, L("Tabellen mit Namen"),
                 L("Jede Tabelle und jedes Element, das auf einer Tabelle beruht, hat einen Namen: eine <caption> mit Text, ein aria-label oder ein aria-labelledby. Bei einem Diagramm ist die <caption> sein Titel. Ob der Name aussagekräftig ist, kann die App nicht beurteilen; fehlt er, ist das ein Hinweis."),
                 L("Setze eine <caption> als erstes Kind der Tabelle."), ["1.3.1"], steps: [.toCheck]),
        checked(.emptyHeadings, .structure, L("Leere Überschriften"),
                 L("Jede Überschrift (<h2> bis <h6>) enthält Text oder ein Bild mit Alternativtext. Auch eine leere Überschrift erscheint für Screenreader in der Überschriftennavigation, ohne dass sich ihr Zweck erschließt."),
                 L("Fülle die Überschrift oder entferne sie."), ["1.3.1", "2.4.6"]),
        checked(.emptyElements, .structure, L("Leere Absätze"),
                 L("Jeder Absatz enthält Text oder ein Bild. Absatzelemente werden nicht für visuelle Abstände verwendet. Das ist kein expliziter Verstoß gegen WCAG, aber eine Empfehlung der Barrierefreiheit (Best Practice)."),
                 L("Entferne den leeren Absatz. Für Abstand sorgen die Klassen und Abstände des Themes."), ["1.3.1"], steps: [.toCheck]),
        themselves("datenvisualisierung", .structure, L("Datenvisualisierungen als Tabelle"),
                 L("Datenvisualisierungen (Diagramm, Matrix, Vergleich) lassen sich semantisch am besten als Tabellen darstellen; die Klasse legt dann nur die Darstellung fest. So bleiben die Daten für Screenreader eine Struktur. Das ist kein WCAG-Erfordernis, aber eine Empfehlung der Barrierefreiheit (Best Practice)."),
                 L("Schreibe die Daten als Tabelle mit <caption> und Kopfzellen und wähle die Darstellung mit einer Klasse, zum Beispiel chart-bar oder matrix."), ["1.3.1"]),
        partially(.readingOrder, .structure, L("Lesereihenfolge"),
                 L("Die Reihenfolge im HTML ist die Lesereihenfolge. Die App meldet CSS, das Inhalte optisch verschiebt, zum Beispiel position: absolute oder order; ob die Reihenfolge dann noch stimmt, kann sie nicht beurteilen, darum gibt es dafür einen Hinweis. Die Klassen push-… ändern nur die Optik, die Reihenfolge im HTML bleibt die Lesereihenfolge."),
                 L("Schreibe das HTML in der Reihenfolge, in der man lesen soll, und verschiebe nichts per CSS."), ["1.3.2"], steps: [.toCheck]),
        themselves("beschreibende-title", .structure, L("Beschreibende Titel"),
               L("Der Folientitel sagt, worum es auf der Folie geht. Wer mit dem Screenreader durch die Folien navigiert, entscheidet am Titel, ob er weiterliest."),
               L("Formuliere den Titel als Aussage oder Thema, zum Beispiel „Weniger Callbacks mit async/await“ statt „Folie 3“ oder „Weiter“."), ["2.4.6"]),
        // Images and media
        checked(.textAlternative, .imagesAndMedia, L("Textalternativen"),
                 L("Jedes Bild hat ein alt-Attribut mit einer Beschreibung; ein rein dekoratives Bild hat alt=\"\". Eine SVG-Grafik hat <title>, aria-label oder aria-labelledby oder ist mit aria-hidden=\"true\" als dekorativ markiert."),
                 L("Ergänze bei einem Bild eine Beschreibung im alt-Attribut, bei einer SVG-Grafik einen <title> oder aria-label. Ist es nur Dekoration, setze alt=\"\" bzw. aria-hidden=\"true\"."), ["1.1.1"]),
        partially(.textAlternativeQuality, .imagesAndMedia, L("Gute Alternativtexte"),
                 L("Ein guter Alternativtext beschreibt, was das Bild zeigt und wozu es da ist. Die App meldet einen Text, der mit einer Floskel wie „Bild von“ beginnt, ein Dateiname ist oder länger als 125 Zeichen ist; Längeres gehört in eine Langbeschreibung. Ob der Text das Bild wirklich gut beschreibt, kann sie nicht beurteilen, darum gibt es dafür einen Hinweis."),
                 L("Schreibe kurz, was das Bild zeigt und wozu es da ist, ohne „Bild von“ davor."), ["1.1.1"], steps: [.toCheck]),
        themselves("chart-langbeschreibung", .imagesAndMedia, L("Komplexe Bilder"),
               L("Ein Bild mit viel Information, etwa eine Infografik, ein Schema oder ein Diagramm als Bild, braucht neben dem kurzen Alternativtext eine ausführliche Beschreibung in Worten, die seinen Inhalt vollständig wiedergibt."),
               L("Beschreibe die Aussage des Bildes, seine Teile und die wichtigsten Werte als Text, zum Beispiel in der Bildunterschrift (<figcaption>) oder im Text der Folie."), ["1.1.1"]),
        themselves("images-with-text", .imagesAndMedia, L("Text als Text, nicht als Bild"),
               L("Text steht als Text auf der Folie, nicht in einem Bild: Er lässt sich dann vergrößern, kopieren und vorlesen. Das gilt besonders für Code, der als Code-Block statt als Screenshot eingefügt wird. Ausnahme sind Logos."),
               L("Schreibe den Text ins HTML und Code in einen Code-Block."), ["1.4.5"]),
        checked(.video, .imagesAndMedia, L("Videos"),
                 L("Jedes Video hat Bedienelemente (controls) und startet nicht von selbst mit Ton. Mit Ton braucht es Untertitel (<track kind=\"captions\">) und die Angabe, ob eine Audiodeskription nötig ist (data-audio-description): eine Beschreibung dessen, was nur zu sehen ist. Ohne Ton (muted) braucht es eine Beschreibung in einer <figcaption> oder mit aria-describedby. Ob Untertitel und Beschreibung zum Video passen, kann die App nicht beurteilen, darum gibt es dafür einen Hinweis."),
                 L("Ergänze controls, Untertitel oder die Beschreibung, so wie es der Befund nennt."), ["2.1.1", "1.4.2", "1.2.2", "1.2.1", "1.2.5"], steps: [.toCheck]),
        // Color and contrast
        checked(.contrast, .colorAndContrast, L("Kontrast im Theme"),
                 L("Die Farben des Themes halten die Mindestkontraste ein: 4,5 : 1 für Text, 3 : 1 für große Schrift wie Überschriften und für Rahmen, Pfeile, Linien und Diagrammfarben. Geprüft werden alle Farbpaare des Themes, zum Beispiel Text auf Hintergrund, Links, Akzent und Callouts. Farben, die eine Folie selbst setzt, kennt diese Regel nicht."),
                 L("Wähle im Theme-Editor eine hellere oder dunklere Farbe. Der Editor zeigt den Kontrast jedes Paares an."), ["1.4.3", "1.4.11"]),
        checked(.tokenColors, .colorAndContrast, L("Farben aus dem Theme"),
                 L("Farben in der Folie kommen aus den Tokens des Themes, weil die App nur dort den Kontrast sichert. Eine feste Farbe, zum Beispiel #…, rgb() oder ein Farbname, im style-Attribut, in einem <style>-Block oder in SVG kann sie nicht prüfen; darum gibt es dafür einen Hinweis."),
                 L("Nimm Klassen wie muted oder box, <mark> zum Hervorheben oder var(--color-…). Bleibt die feste Farbe, prüfe den Kontrast selbst (4,5 : 1 für Text)."), ["1.4.3"], steps: [.toCheck]),
        checked(.background, .colorAndContrast, L("Hintergrund"),
                 L("Der Text auf dem Hintergrund einer Folie muss an allen Stellen lesbar bleiben (4,5 : 1, für Überschriften 3 : 1)."),
                 L("Setze den Hintergrund im Reiter „Hintergrund“ und wähle hellere oder dunklere Farben, bei einem Bild Abschwächen, Titel im Kasten oder eine andere Textfarbe auf Bild."), ["1.4.3"], steps: [.violation, .toCheck]),
        `internal`(partially(.textOnImage, .colorAndContrast, L("Text auf Bild"),
                 L("Ein Hintergrundbild ohne Abschwächen und ohne Kasten bekommt immer einen Hinweis, den Kontrast des Textes selbst zu prüfen. Der Hinweis nennt keinen Wert."),
                 L("Wähle Bild abschwächen, Titel im Kasten oder eine andere Textfarbe auf Bild."), ["1.4.3"], steps: [.toCheck])),
        themselves("color-not-allein", .colorAndContrast, L("Farbe und Lage nicht als einziges Mittel"),
               L("Informationen, Anweisungen und Verweise hängen nicht nur an Farbe, Form oder Lage („siehe die rote Spalte“, „im Kasten rechts“). Callouts und Diagramme der App haben dafür ein zweites Merkmal, ein Symbol oder die Beschriftung der Werte."),
               L("Nenne den Namen oder den Inhalt statt Farbe oder Lage und ergänze zur Farbe Text, ein Symbol oder ein Muster."), ["1.3.3", "1.4.1"]),
        // Language and links
        checked(.language, .languageAndLinks, L("Sprache"),
                 L("Das Deck hat eine gültige Sprache, damit Screenreader die richtige Aussprache wählen. Fremdsprachige Passagen haben ein gültiges lang-Attribut."),
                 L("Wähle die Sprache beim HTML-Export. Setze um jeden fremdsprachigen Ausdruck ein <span lang=\"en\">."), ["3.1.1", "3.1.2"]),
        checked(.links, .languageAndLinks, L("Linktexte"),
                 L("Ein guter Linktext beschreibt sein Ziel, allein oder im Zusammenhang mit dem umgebenden Satz. „hier“, „mehr“ und nackte URLs werden nicht empfohlen. Ein Link ohne Text ist für Screenreader nicht erkennbar."),
                 L("Schreibe, wohin der Link führt, zum Beispiel „Zur WCAG-Spezifikation“ statt „hier“."), ["2.4.4"], steps: [.toCheck]),
        // Motion
        `internal`(checked(.motion, .structure, L("Bewegung"),
                 L("Eine Folie mit animation, transition oder @keyframes bekommt einen Hinweis: Im Vortrag kann das Publikum die Bewegung nicht abschalten. Nichts bewegt sich von selbst länger als 5 Sekunden, nichts blitzt öfter als dreimal pro Sekunde, und was sich bewegt, steht auch ohne Bewegung lesbar da. Laufschrift (<marquee>) und <blink> sind ein Verstoß. Im HTML-Export schaltet die App Bewegung ab, wenn das System „Bewegung reduzieren“ meldet."),
                 L("Halte die Bewegung kurz und ruhig oder nimm statischen Text."), ["2.2.2", "2.3.3"], steps: [.violation, .toCheck])),
        `internal`(themselves("blitzen", .structure, L("Nichts blitzt"),
               L("Nichts blitzt öfter als dreimal pro Sekunde, auch nicht in Videos oder GIFs."),
               L("Entferne schnelle Hell-Dunkel-Wechsel."), ["2.3.1"])),
        // Internal, not on the rules page (ADR 0038): motion (the Theme has no concept for it yet), app structure and diagrams (a limit of the presentation, not an accessibility issue: the table remains)
        `internal`(checked(.charts, .structure, L("Diagramme"),
                 L("Die Tabelle hinter einem Diagramm lässt sich nicht zeichnen und bleibt deshalb als Tabelle sichtbar. Jede Zelle braucht eine Zahl; ein Donut verträgt keine negativen Werte und höchstens sechs Teile, und bei mehr als 24 Werten können sich Beschriftungen überdecken."),
                 L("Gib jeder Zelle eine Zahl, fasse kleine Teile zusammen und zeige weniger Werte, wenn sich Beschriftungen überdecken."), [], steps: [.toCheck])),
`internal`(partially(.buildingBlocks, .structure, L("Bausteine passend verwenden"),
                 L("Ablauf (flow-horizontal, flow-vertical), Zyklus (cycle) und Pyramide (pyramid) sind geordnete Listen <ol>, eine Hierarchie (hierarchy) enthält verschachtelte Listen. Ob die Reihenfolge wirklich zählt, prüfst du selbst: <ol> für Reihenfolgen, sonst <ul>."),
                 L("Nimm <ol class=\"flow-horizontal\"> für Schritte, <ul class=\"group-horizontal\"> für Gruppen ohne Reihenfolge und eine verschachtelte Liste für <ul class=\"hierarchy\">."), ["1.3.1"], steps: [.toCheck])),
        `internal`(checked(.slideType, .structure, L("Folienart"),
                 L("Die Folienart ist eine Eigenschaft der Folie. Ihre Hülle, die Klasse im HTML, steht nicht im HTML der Folie."),
                 L("Wähle die Folienart in den Folieneinstellungen und entferne die Klasse aus dem HTML."), [], steps: [.toCheck])),
    ] }

    private static func `internal`(_ entry: Entry) -> Entry {
        var e = entry
        e.`internal` = true
        return e
    }
}

extension RuleID {
    public var info: RuleInfo { RuleCatalog.info(identifier: rawValue)! }
}
