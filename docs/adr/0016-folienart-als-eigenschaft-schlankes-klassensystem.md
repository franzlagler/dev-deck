---
status: accepted
---

# Folienart als Eigenschaft, schlankes Klassensystem

Ersetzt in ADR 0009 die Annahme, dass Vorlagen wie Titelfolie, Section und Statement als Klassen im HTML der Folie stehen.

**Folienart:** Ob eine Folie eine Standardfolie, Titelfolie, Section oder ein Statement ist, ist eine Eigenschaft der Folie – wie ihr Hintergrund (ADR 0012), nicht eine Klasse im HTML. Das HTML enthält nur den Inhalt; das Gerüst hüllt ihn selbst in `<div class="title-slide">` usw. ein. So lässt sich die Folienart wechseln, ohne das HTML umzubauen, Verschachtelungsfehler sind ausgeschlossen, und der Agent setzt sie über ein eigenes Werkzeug (`folienart_setzen`). Die Klassen `title-slide`, `section` und `statement` sind intern; stehen sie von Hand im HTML, ist das ein Befund (Regel 15). Ältere Decks werden beim Öffnen übernommen: Die äußere Hülle wird zur Eigenschaft.

**Klassen:** Wenige Grundklassen mit wenigen Modifikatoren, ähnlich Tailwind, aber mit viel weniger Möglichkeiten:

| Bereich | Klassen |
|---|---|
| Layout | `columns`, `columns-2-1`, `columns-1-2` (ADR 0024) |
| Flächen | `box`, `callout-info` / `-success` / `-warning` / `-error` (ADR 0023) |
| Bausteine | `flow-horizontal`, `flow-vertical`, `group-horizontal`, `group-vertical`, `hierarchy` (ADR 0024) |
| Listen und Titel | `agenda` (`subtitle` entfällt, ADR 0022) |
| Modifikatoren | `muted`, `visually-hidden`, `push-bottom` (schiebt ein Element und alles danach an den unteren Rand von Folie oder Spalte – nur Optik, die Lesereihenfolge bleibt), `push-right` (so breit wie der Inhalt, am rechten Rand; mit `push-bottom` unten rechts) |

`columns` ersetzt `split-50-50`, `split-33-66`, `split-66-33` und `tiles`: Direkt unter dem Titel füllt es die Höhe, bei vielen Elementen bricht es um. `box` ersetzt `surface`; ob ein Kasten einen Rahmen hat, legt das Theme fest (`--color-box-border`, `--border-width`), nicht die Folie. Ältere Klassen werden beim Öffnen umbenannt.

**Volle Breite:** Es gibt keine Klasse für die Breite. Alles, was Text oder Struktur trägt – Absätze, Listen, Kästen, Hinweise, Code, Bausteine, Tabellen –, nutzt die volle Breite seines Bereichs; Bilder und Videos behalten ihre natürliche Größe und passen sich ein. Schmaler wird etwas nur über `columns`.

## Consequences

Gestaltungsoptionen „Zwei Spalten“ (Abstand, Trennlinie) gelten für `columns`. Das Einfügen-Fenster, die Vorlagen und der Agent verwenden nur das neue Vokabular. Frühere `surface`-Kästen erhalten den Rahmen des Themes.
