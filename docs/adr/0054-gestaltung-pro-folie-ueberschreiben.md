---
status: accepted (ersetzt Teile von ADR 0047)
---

# Gestaltung pro Folie überschreiben, Reiter „Format“

Ersetzt den Satz aus ADR 0047, dass bei gerahmten Folien allein das Theme das Layout festlegt.

**Entscheidung:** Eine gerahmte Folie (Titelfolie, Agenda, Section, Statement) kann die Gestaltungsoptionen ihres Folientyps einzeln überschreiben: Ausrichtung, Vertikale Lage, Größe, Farbe von Untertitel und Dachzeile, bei der Agenda Anordnung und Aufzählungszeichen. Der Hintergrund war schon überschreibbar (ADR 0012, 0015, 0053).

- **Speicher:** Die Folie hat eine schmale Liste `gestaltung` (Schlüssel der Option → Wert), im Manifest des Packages nur für Folien, die abweichen. Was nicht gesetzt ist, gilt „Wie im Theme“. Ein ungültiger Schlüssel oder Wert, eine Option eines anderen Folientyps oder ein fester Wert (ADR 0047) wird ignoriert.
- **Wirkung:** Das Theme der Folie ist das Theme des Decks mit den Überschreibungen. In der Bearbeitung gilt es für die ganze Vorschau. Im HTML-Export bekommt die Folie `data-format="n"`, und nur die Regeln, die von denen des Themes abweichen, stehen zusätzlich im Stylesheet – auf diese Folie begrenzt, wie schon beim Hintergrund (`data-background`).
- **Freie Folien** haben im Theme keine Layoutoptionen (ADR 0047) und damit auch keine Überschreibungen.
- **Oberfläche:** Der Reiter „Hintergrund“ im Inspektor heißt „Format“, wie das Format-Menü, und enthält dieselben Gruppen und Zeilen wie der Theme-Editor. Eine Abweichung vom Theme ist erkennbar markiert und lässt sich pro Zeile und für alle zurücksetzen. Die Agenda-Option „Format“ der Zahl heißt „Zählweise“.
- **Kontrast:** Er wird für die Folie mit ihren Überschreibungen geprüft, mit denselben Regeln und Befunden wie für das Theme.
- **Agent:** Ein Werkzeug setzt und entfernt Überschreibungen einer Folie.

**Warum:** Ein Deck braucht einzelne Ausnahmen – eine Titelfolie links statt mittig, eine Agenda waagerecht –, ohne dafür ein zweites Theme anzulegen. Die Überschreibungen sind schmal und gelten nur dort, wo sie stehen; das Theme bleibt die Grundlage.
