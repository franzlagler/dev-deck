---
status: accepted
---

# Eine Klasse je Variante, Hervorheben mit `<mark>`

Ersetzt in ADR 0016 die Kombinationen `columns` + `wide-left`/`wide-right`, `flow` + `vertical` und die Klassen `group` und `accent`. Führt den Grundsatz aus ADR 0023 für das ganze Klassensystem fort.

**Grundsatz:** Jede Klasse wirkt allein; es gibt keine zwei Klassen, die nur zusammen etwas bedeuten. Hat ein Baustein einen Normalfall, trägt er den Grundnamen, Abweichungen hängen einen Zusatz an. Hat er keinen, steht die Variante immer dabei.

| Bereich | Klassen |
|---|---|
| Spalten | `columns` (gleich breit, beliebig viele, bricht um), `columns-2-1`, `columns-1-2` (feste Anteile) |
| Ablauf | `flow-horizontal`, `flow-vertical` |
| Gruppe | `group-horizontal`, `group-vertical` (neu: Kästen untereinander) |
| Hinweis | `callout-info`, `callout-success`, `callout-warning`, `callout-error` (ADR 0023) |

**Spalten nach Anteilen:** Jede Ziffer ist eine Spalte, ihr Wert der Anteil wie bei `fr` in CSS. Eine Klasse mit Ziffern legt Zahl und Verhältnis fest und bricht nicht um. Weitere Aufteilungen folgen demselben Schema, z. B. später `columns-1-2-1` für drei Spalten mit breiter Mitte – statt neuer Wörter wie „wide-middle“.

**Hervorheben mit `<mark>`:** Es gibt keine Klasse zum Hervorheben. Im Text markiert `<mark>` eine Stelle; steht `<mark>` direkt in einem Eintrag eines Ablaufs, einer Gruppe oder einer Hierarchie, wird der ganze Kasten hervorgehoben (`li:has(> mark)`). Screenreader sagen „hervorgehoben“ an – die Bedeutung hängt nicht nur an der Farbe (WCAG 1.4.1). Das Theme gestaltet beides in der Akzentfarbe mit Schrift auf Akzent, ein bereits geprüftes Kontrastpaar. Verworfen: eine Klasse `highlight` oder `mark` – sie wäre reine Optik, und eine Klasse mit dem Namen des Elements lädt zur Verwechslung ein (`<span class="mark">` statt `<mark>`).

## Consequences

Beim Öffnen eines Decks werden die alten Klassen übernommen: `columns wide-left` → `columns-2-1`, `columns wide-right` → `columns-1-2`, `flow` → `flow-horizontal`, `flow vertical` → `flow-vertical`, `group` → `group-horizontal`; ein Eintrag mit `accent` bekommt seinen Inhalt in `<mark>`. Ein einzelner hervorgehobener Kasten (`box accent`) verliert die Hervorhebung, weil `box` keinen Eintrag hat, an dem `<mark>` den Kasten färben könnte. Stylesheet, Vorlagen, Elemente, Klassen-Vorschläge, Referenz und Agent-Vorgaben kennen nur noch die neuen Klassen.
