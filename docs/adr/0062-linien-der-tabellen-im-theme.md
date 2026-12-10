# 0062 – Linien der Tabellen und Innenabstand der Kästen im Theme

Status: angenommen; die senkrechten Linien zwischen den Spalten entfallen seit ADR 0077

## Kontext

Tabellen hatten feste Kopfzellen in Akzentfarbe, einen Außenrahmen mit Radius und Zeilenlinien. Das passte nicht zum Charakter aller Themes.

## Entscheidung

- Tabellen arbeiten mit Linien, überall: kein Rahmen, keine Füllung. Kopfzeile und Zeilenkopf tragen eine dicke Linie (mindestens die Linienstärke) in der Überschriftenfarbe, alle anderen Linien sind dünn (1 px) in der Rasterfarbe (`color-chart-grid`).
- Die leere Zelle oben links bei Kopfzeile und Zeilenkopf gehört zu beiden Köpfen und trägt ihre Linien.
- Zwei Tokens im Reiter „Diagramme und Tabellen“ (Abschnitt „Tabellen“, seit ADR 0065; zuerst im Reiter „Kästen“): `table-lines-vertical` (`off`, `on`: senkrechte Linien zwischen den Spalten) und `table-lines-weight` (`header`: nur Kopf dick; `all`: alle Linien dick). Standard in allen Themes: `off` und `header`.
- Die Matrix besteht aus einzelnen Kästen. Ihre Köpfe sind nur Beschriftung in Überschriftenfarbe, ohne Fläche und ohne Linie; die Zellen bleiben Kästen.
- Faustregel für die drei Tabellen-Bausteine: Linien lesen Daten, Kästen ordnen Felder ein. Tabelle und Vergleich (`comparison`: gleich breite, zentrierte Spalten) haben dieselben Linien und folgen denselben Theme-Optionen; die Matrix besteht aus Kästen.
- Callout-Stil bekommt „Ohne“ (weder Streifen noch Rahmen). Der Rahmen folgt der Rahmenstärke der Kästen: Ohne Rahmen bei den Kästen auch keiner beim Callout.
- Boxen, Abläufe, Gruppen, Hierarchien und Matrizen haben eigene Innenabstände (`space-box-y`, `space-box-x`).

## Folgen

Tabellen sehen in allen Themes gleich gebaut aus und übernehmen nur Farben, Schriften und Linienstärke des Themes. Gefüllte Kopfzellen und der Tabellenrahmen entfallen; Füllungen (hell oder im Ton des Akzents) wären eine spätere Option. Die Versionen der mitgelieferten Themes sind erhöht.
