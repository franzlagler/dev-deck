import Foundation

/// Ein Abschnitt eines Hilfekapitels: Überschrift und Text.
public struct HilfeAbschnitt: Equatable, Sendable {
    public let ueberschrift: String
    public let text: String
}

/// Ein Kapitel des Hilfefensters. Das Kapitel „Kurzbefehle“ hat keine Abschnitte, es besteht aus der Tabelle.
public struct HilfeKapitel: Equatable, Sendable, Identifiable {
    public let id: String
    public let titel: String
    /// SF Symbol in der Liste der Kapitel.
    public let symbol: String
    public let abschnitte: [HilfeAbschnitt]
}

/// Ein Kurzbefehl: Name wie im Menü und die Tasten.
public struct Kurzbefehl: Equatable, Sendable {
    public let name: String
    public let tasten: String
}

public struct KurzbefehlGruppe: Equatable, Sendable {
    public let name: String
    public let befehle: [Kurzbefehl]
}

/// Inhalt von Hilfe ▸ Dev Deck Hilfe (ADR 0052): Erste Schritte, Folienarten, Kurzbefehle. Die Texte folgen der Sprache der App.
/// Die Kurzbefehle stehen hier ein zweites Mal neben den Menüs der App; ändert sich einer, ändert er sich auch hier.
public enum Hilfe {
    private static func t(_ text: String) -> String { Lokalisierung.anzeige(text) }
    private static func abschnitt(_ ueberschrift: String, _ text: String) -> HilfeAbschnitt {
        HilfeAbschnitt(ueberschrift: t(ueberschrift), text: t(text))
    }

    public static var kapitel: [HilfeKapitel] {
        [
            HilfeKapitel(id: "erste-schritte", titel: t("Erste Schritte"), symbol: "sparkles", abschnitte: [
                abschnitt("Eine Folie anlegen",
                          "Folie ▸ Neue Folie … (⌥⌘N) öffnet die Vorlagen: Titelfolie, Agenda, Section, Statement, Vollbild und Leer. Jede neue Folie hat einen Titel; er ist ihre Überschrift."),
                abschnitt("Inhalt einfügen",
                          "Einfügen ▸ Element … (⌥⌘E) setzt Listen, Bilder, Tabellen, Code-Blöcke, Diagramme und Bausteine in das HTML der Folie. Das HTML-Feld bleibt der Ort, an dem du alles bearbeitest."),
                abschnitt("Ein Theme wählen",
                          "Format ▸ Themes verwalten … (⌥⌘T). Ein Theme legt Farben, Schrift, Größen, Rahmen und das Layout der gerahmten Folien fest. In den Folien selbst stehen keine Farben."),
                abschnitt("Befunde prüfen",
                          "Der Inspektor „Befunde“ (⌥⌘1) zeigt, was für die Barrierefreiheit offen ist. Ein Verstoß ist nachgewiesen. Einen Hinweis kann die App nicht sicher beurteilen: Prüfe ihn selbst."),
                abschnitt("Präsentieren und weitergeben",
                          "Abspielen ▸ Präsentieren (⌥⌘P) startet den Vortrag. Unter Ablage ▸ Exportieren … (⇧⌘E) wählst du HTML oder PDF: HTML ist barrierefrei, PDF nicht."),
                abschnitt("Tasten beim Präsentieren",
                          "Weiter mit →, Bild ↓ oder der Leertaste, zurück mit ← oder Bild ↑. Pos1 springt zur ersten, Ende zur letzten Folie. Eine Zahl und dann die Eingabetaste springt zu dieser Folie. B schaltet das Bild schwarz, V startet oder hält Videos an, P zeigt die Presenter-Ansicht, bei zwei Bildschirmen tauscht S die Bildschirme. Esc beendet den Vortrag."),
                abschnitt("Fernbedienung",
                          "Unter Einstellungen ▸ Präsentieren schaltest du die Fernbedienung ein. Beim Präsentieren zeigt Dev Deck einen QR-Code und eine PIN; dein iPhone steuert dann weiter, zurück und das Beenden des Vortrags, das nach einem kurzen Countdown gilt."),
                abschnitt("Mit Claude arbeiten",
                          "Schalte unter Einstellungen ▸ Agent „Agent verwenden“ ein, wähle Claude Code oder Claude Desktop und folge den Schritten. Dort stellst du auch ein, was Claude darf: nur lesen, bearbeiten oder auch Folien löschen. Hilfe ▸ Agent einrichten … öffnet diese Seite der Einstellungen."),
            ]),
            HilfeKapitel(id: "folienarten", titel: t("Folienarten"), symbol: "rectangle.on.rectangle", abschnitte: [
                abschnitt("Gerahmte Folien",
                          "Titelfolie, Agenda, Section, Statement und Vollbild legt das Theme fest: Ausrichtung, Größe, Hintergrund und Nummern. Eine einzelne Folie weicht davon im Reiter „Format“ (⌥⌘3) ab; was vom Theme abweicht, ist markiert und lässt sich zurücksetzen. Das HTML enthält nur den Inhalt. Layoutklassen wie columns oder push-bottom wirken dort nicht."),
                abschnitt("Agenda",
                          "Jeder Punkt der Liste hat einen Haupttext und kann eine Unterzeile haben: <li>Haupttext<p>Unterzeile</p></li>. Die Vorlage legt jeden Punkt mit einer Unterzeile an. Lösche sie, wo du sie nicht brauchst; ohne Unterzeilen wird der Haupttext größer."),
                abschnitt("Freie Folien",
                          "Leer ist eine freie Folie. Du gestaltest sie mit Klassen: Spalten (columns), Verschieben (push-…), Bausteine und Diagramme. Das Theme liefert nur Farben, Rahmen und Größen."),
                abschnitt("Die Folienart",
                          "Sie ist eine Eigenschaft der Folie und steht nicht im HTML. Du legst sie beim Anlegen mit der Vorlage fest; ein Agent kann sie später ändern."),
                abschnitt("Klassen und Regeln",
                          "Hilfe ▸ Klassen nachschlagen zeigt jede Klasse mit einem Schema. Hilfe ▸ Regeln nachschlagen erklärt die Regeln der Barrierefreiheit."),
            ]),
            HilfeKapitel(id: "kurzbefehle", titel: t("Kurzbefehle"), symbol: "command", abschnitte: []),
        ]
    }

    public static var kurzbefehle: [KurzbefehlGruppe] {
        func gruppe(_ name: String, _ befehle: [(String, String)]) -> KurzbefehlGruppe {
            KurzbefehlGruppe(name: t(name), befehle: befehle.map { Kurzbefehl(name: t($0.0), tasten: $0.1) })
        }
        return [
            gruppe("Folie", [("Neue Folie …", "⌥⌘N"), ("Folie nach oben", "⌥⌘↑"), ("Folie nach unten", "⌥⌘↓")]),
            gruppe("Einfügen", [("Element …", "⌥⌘E"), ("Code-Block", "⌥⌘K")]),
            gruppe("Inspektor", [("Befunde", "⌥⌘1"), ("Notizen", "⌥⌘2"), ("Format", "⌥⌘3"), ("Medien", "⌥⌘4")]),
            gruppe("Format", [("Themes verwalten …", "⌥⌘T")]),
            gruppe("Abspielen", [("Präsentieren", "⌥⌘P")]),
            gruppe("Exportieren", [("Exportieren …", "⇧⌘E")]),
            gruppe("Im HTML-Feld", [("HTML einrücken", "⌃⌘I"), ("Code-Schritt zurück", "⌥⌘←"), ("Code-Schritt vor", "⌥⌘→")]),
            gruppe("Hilfe", [("Dev Deck Hilfe", "⇧⌘/"), ("Klassen nachschlagen", "⌥⌘R")]),
        ]
    }
}
