# 0051 – Abstrakte Vorschau aller Klassen

**Entscheidung:** Die Klassen-Referenz zeigt für **jede Klasse** ein Schema statt einer Folie im Theme: Anordnung (`columns`, `push-…`), Flächen (`box`, `callout-…`), Bausteine (`flow-…`, `group-…`, `hierarchy`, `cycle`, `pyramid`, `matrix`, `comparison`, `chart-…`), Text (`muted`, `visually-hidden`) und die Größenstufen (`size-…`). Ein Schema besteht aus Flächen in Anteilen der Folie: grau für Titel und Text zum Einordnen, in der Akzentfarbe das Element, das die Klasse bewegt oder teilt, als Kasten, Hinweis oder Diagrammteil, was sie bewirkt; gestrichelt ein Zielbereich oder eine Hervorhebung.

**Warum:** Ein Schema zeigt die Struktur in jedem Theme gleich, ist schnell zu lesen und braucht kein Rendern. Bei der Anordnung kommt es darauf an, wo etwas sitzt; bei Bausteinen und Größen auf die Form und die Reihenfolge, nicht auf die Farben des Decks. Wie es im eigenen Theme aussieht, zeigen der Theme-Editor und die Vorschau der Folie.

**Hell und dunkel:** Das Schema nutzt Systemfarben und wechselt mit dem hellen oder dunklen Erscheinungsbild der App. Ohne Beschriftung darunter; VoiceOver liest „Schema von …“.

**Technik:** `Klassen.schema(fuer:)` liefert die Flächen (Rechteck, Kreis, Ringstück, Linie, Pfeil) als Daten in der Fachlogik; die App zeichnet sie. Ein Test stellt sicher, dass jede Klasse des Katalogs ein Schema hat und alle Flächen innerhalb der Folie liegen.
