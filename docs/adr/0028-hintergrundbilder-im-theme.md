---
status: accepted
---

# Hintergrundbilder im Theme, Vorrang der Folie

Ersetzt in ADR 0015 „Wie bisher wählt jede Folie ihr Bild selbst; sieht das Theme ein Bild vor und die Folie hat keines, zeigt die Bearbeitung das Platzhalterbild, Präsentation und Export die Hintergrundfarbe“ und in ADR 0009 den Satz, Hintergrundbilder gehörten nicht ins Theme.

**Was:** Ein Theme kann je Bereich mit Hintergrund „Bild“ (Titelfolie, Section, Statement, Titel + Inhalt, Zwei Spalten, Agenda) ein eigenes Bild mitbringen. Eine Folie ohne eigenen Hintergrund zeigt dieses Bild – in Bearbeitung, Präsentation und Export. Wählt die Folie im Inspektor ein eigenes Bild (oder eine Farbe, einen Verlauf), gilt das; „Bild des Themes“ führt zur Vorgabe zurück. Das Bild ist Dekor, ohne Textalternative.

**Kontrast:** unverändert über Kasten oder Schleier, berechnet für den schlimmsten Fall – unabhängig vom Bild. (Eine Darstellung ohne Kasten und Schleier mit Prüfung des Bildes folgt als eigene Scheibe.)

**Speicher:** Die Bilder gehören zum Theme, aber nicht in dessen JSON: In der Theme-Bibliothek liegen sie neben `themes.json`, in jedem Deck im Paket neben `theme.json` – ein Deck bleibt so auf jedem Rechner vollständig. Beim Hinzufügen verkleinert die App ein Bild auf höchstens 2560 px Breite und speichert es komprimiert. Ein geändertes Bild erhöht die Version des Themes; Decks bekommen das Update angeboten.

## Consequences

HTML- und PDF-Export betten die Bilder ein wie die Medien der Folien. Die Vorschau im Theme-Editor zeigt das echte Bild statt des Platzhalters. Themes ohne Bild verhalten sich wie bisher.
