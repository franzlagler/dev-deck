import Foundation

/// A section of a help chapter: heading and text.
public struct HelpSection: Equatable, Sendable {
    public let heading: String
    public let text: String
}

/// A chapter of the help window. The chapter „Kurzbefehle“ has no sections, it consists of the table.
public struct HelpChapter: Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String
    /// SF Symbol in the chapter list.
    public let symbol: String
    public let sections: [HelpSection]
}

/// A keyboard shortcut: name as in the menu, and the keys.
public struct Shortcut: Equatable, Sendable {
    public let name: String
    public let keys: String
}

public struct ShortcutGroup: Equatable, Sendable {
    public let name: String
    public let commands: [Shortcut]
}

/// Content of Hilfe ▸ Dev Deck Hilfe (ADR 0052): „Erste Schritte“, Folienarten, „Kurzbefehle“. The texts follow the app language.
/// The shortcuts appear here a second time alongside the app's menus; if one changes, it changes here too.
public enum Help {
    private static func t(_ text: String) -> String { Localization.display(text) }
    private static func section(_ heading: String, _ text: String) -> HelpSection {
        HelpSection(heading: t(heading), text: t(text))
    }

    public static var chapter: [HelpChapter] {
        [
            HelpChapter(id: "first-steps", title: t("Erste Schritte"), symbol: "sparkles", sections: [
                section("Eine Folie anlegen",
                          "Folie ▸ Neue Folie … (⌥⌘N) öffnet die Vorlagen: Titelfolie, Agenda, Section, Statement, Vollbild und Leer. Jede neue Folie hat einen Titel; er ist ihre Überschrift."),
                section("Inhalt einfügen",
                          "Einfügen ▸ Element … (⌥⌘E) setzt Listen, Bilder, Tabellen, Code-Blöcke, Diagramme und Bausteine in das HTML der Folie. Das HTML-Feld bleibt der Ort, an dem du alles bearbeitest."),
                section("Ein Theme wählen",
                          "Format ▸ Themes verwalten … (⌥⌘T). Ein Theme legt Farben, Schrift, Größen, Rahmen und das Layout der gerahmten Folien fest. In den Folien selbst stehen keine Farben."),
                section("Befunde prüfen",
                          "Der Inspektor „Befunde“ (⌥⌘1) zeigt, was für die Barrierefreiheit offen ist. Ein Verstoß ist nachgewiesen. Einen Hinweis kann die App nicht sicher beurteilen: Prüfe ihn selbst."),
                section("Präsentieren und weitergeben",
                          "Abspielen ▸ Präsentieren (⌥⌘P) startet den Vortrag. Unter Ablage ▸ Exportieren … (⇧⌘E) wählst du HTML oder PDF: HTML ist barrierefrei, PDF nicht."),
                section("Tasten beim Präsentieren",
                          "Weiter mit →, Bild ↓ oder der Leertaste, zurück mit ← oder Bild ↑. Pos1 springt zur ersten, Ende zur letzten Folie. Eine Zahl und dann die Eingabetaste springt zu dieser Folie. B schaltet das Bild schwarz, V startet oder hält Videos an, P zeigt die Presenter-Ansicht, bei zwei Bildschirmen tauscht S die Bildschirme. Esc beendet den Vortrag."),
                section("Fernbedienung",
                          "Unter Einstellungen ▸ Präsentieren schaltest du die Fernbedienung ein. Beim Präsentieren zeigt Dev Deck einen QR-Code und eine PIN; dein iPhone steuert dann weiter, zurück und das Beenden des Vortrags, das nach einem kurzen Countdown gilt."),
                section("Mit Claude arbeiten",
                          "Schalte unter Einstellungen ▸ Agent „Agent verwenden“ ein, wähle Claude Code oder Claude Desktop und folge den Schritten. Dort stellst du auch ein, was Claude darf: nur lesen, bearbeiten oder auch Folien löschen. Hilfe ▸ Agent einrichten … öffnet diese Seite der Einstellungen."),
            ]),
            HelpChapter(id: "slideTypes", title: t("Folienarten"), symbol: "rectangle.on.rectangle", sections: [
                section("Gerahmte Folien",
                          "Titelfolie, Agenda, Section, Statement und Vollbild legt das Theme fest: Ausrichtung, Größe, Hintergrund und Nummern. Eine einzelne Folie weicht davon im Reiter „Format“ (⌥⌘3) ab; was vom Theme abweicht, ist markiert und lässt sich zurücksetzen. Das HTML enthält nur den Inhalt. Layoutklassen wie columns oder push-bottom wirken dort nicht."),
                section("Agenda",
                          "Jeder Punkt der Liste hat einen Haupttext und kann eine Unterzeile haben: <li>Haupttext<p>Unterzeile</p></li>. Die Vorlage legt jeden Punkt mit einer Unterzeile an. Lösche sie, wo du sie nicht brauchst; ohne Unterzeilen wird der Haupttext größer."),
                section("Freie Folien",
                          "Leer ist eine freie Folie. Du gestaltest sie mit Klassen: Spalten (columns), Verschieben (push-…), Bausteine und Diagramme. Das Theme liefert nur Farben, Rahmen und Größen."),
                section("Die Folienart",
                          "Sie ist eine Eigenschaft der Folie und steht nicht im HTML. Du legst sie beim Anlegen mit der Vorlage fest; ein Agent kann sie später ändern."),
                section("Klassen und Regeln",
                          "Hilfe ▸ Klassen nachschlagen zeigt jede Klasse mit einem Schema. Hilfe ▸ Regeln nachschlagen erklärt die Regeln der Barrierefreiheit."),
            ]),
            HelpChapter(id: "shortcuts", title: t("Kurzbefehle"), symbol: "command", sections: []),
        ]
    }

    public static var shortcuts: [ShortcutGroup] {
        func group(_ name: String, _ commands: [(String, String)]) -> ShortcutGroup {
            ShortcutGroup(name: t(name), commands: commands.map { Shortcut(name: t($0.0), keys: $0.1) })
        }
        return [
            group("Folie", [("Neue Folie …", "⌥⌘N"), ("Folie nach oben", "⌥⌘↑"), ("Folie nach unten", "⌥⌘↓")]),
            group("Einfügen", [("Element …", "⌥⌘E"), ("Code-Block", "⌥⌘K")]),
            group("Inspektor", [("Befunde", "⌥⌘1"), ("Notizen", "⌥⌘2"), ("Format", "⌥⌘3"), ("Medien", "⌥⌘4")]),
            group("Format", [("Themes verwalten …", "⌥⌘T")]),
            group("Abspielen", [("Präsentieren", "⌥⌘P")]),
            group("Exportieren", [("Exportieren …", "⇧⌘E")]),
            group("Im HTML-Feld", [("HTML einrücken", "⌃⌘I"), ("Code-Schritt zurück", "⌥⌘←"), ("Code-Schritt vor", "⌥⌘→")]),
            group("Hilfe", [("Dev Deck Hilfe", "⇧⌘/"), ("Klassen nachschlagen", "⌥⌘R")]),
        ]
    }
}
