---
status: accepted
---

# Keine senkrechten Linien zwischen den Spalten

Ändert ADR 0062 und 0065.

**Entscheidung:** Das Token `table-lines-vertical` entfällt. Tabellen haben keine senkrechten Linien zwischen den Spalten mehr. Es bleiben die dicke Kopflinie unter der Kopfzeile und die dicke Linie nach dem Zeilenkopf; sie läuft durch die erste Kopfzelle, damit sie nicht in der Kopfzeile abbricht. `table-lines-weight` bleibt.

**Warum:** Die dünnen Linien und die dicken Hauptlinien wechselten an der Kopfzeile das Gewicht und sahen abgeschnitten aus. Die Spalten trennt der Abstand, die Kopflinie ordnet die Tabelle.

**Folgen:** Ein altes Deck mit `table-lines-vertical` in seinem Theme behält den Wert ungenutzt; er hat keine Wirkung. Der Theme-Editor zeigt die Option nicht mehr.
