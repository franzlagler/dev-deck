---
status: accepted
---

# Befunde: Verstoß und „Zu prüfen“

Ergänzt ADR 0029 und ADR 0030. Schränkt ein, dass jeder Befund für den Agent eine harte Sperre ist und vor Präsentieren und Export warnt.

Ein Befund hat eine **Stufe**:

- **Verstoß** (rot, `xmark.octagon.fill`): Die App hat nachgewiesen, dass die Regel nicht eingehalten ist – etwa kein Alt-Text, eine feste Farbe im HTML oder eine übersprungene Überschriftenebene. Für den Agent bleibt er eine harte Sperre, und vor Präsentieren und Export erscheint die Warnung, wie bisher.
- **Zu prüfen** (orange, `exclamationmark.triangle.fill`, das Warnsymbol): Die Regel gilt weiter, aber die App kann ihre Einhaltung nicht sicher beurteilen – heute nur Regel 16, Text auf unverändertem Hintergrundbild (ADR 0030). Der Nutzer prüft selbst. Das sperrt den Agent nicht, weil er es nicht beheben kann, ohne zu raten, und löst keine Warnung vor Präsentieren oder Export aus: Eine Unterbrechung bei jedem Bild würde dazu erziehen, Warnungen wegzuklicken – auch die, die stimmen.

Die Stufe ist nie nur eine Farbe (WCAG 1.4.1): Sie hat einen Namen und ein Symbol, und VoiceOver sagt sie an. „Zu prüfen“ bleibt sichtbar – in der Befundliste der Folie, als eigene Zahl an der Folie in der Leiste und im Inspektor des Hintergrunds –, nur ohne Dialog.

Für den Agent liefert jeder Befund seine `stufe` (`verstoss` oder `zu_pruefen`), `slide_lesen` und `deck_ueberblick` zählen beide getrennt. Seine Anweisung sagt ihm, dass „zu_pruefen“ nicht sperrt, er den Nutzer aber am Ende darauf hinweist.

Welche Regel in welche Stufe gehört, legt die Regel selbst fest (`Befund.stufe`). Eine Regel gehört nur dann zu „Zu prüfen“, wenn sich ihre Einhaltung mit den Daten der App grundsätzlich nicht nachweisen lässt; wer sie nur bequemer abschwächen will, baut keine Ausnahme.

## Consequences

CLAUDE.md und das Glossar (Befund) nennen die Stufen. Der Begriff „Fehler“ bleibt für Verweisfehler und Schrittfehler reserviert (siehe Glossar, _Avoid_ bei Befund).
