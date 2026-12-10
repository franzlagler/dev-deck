# 0041 – Zyklus, Matrix, Pyramide und Vergleich

**Entscheidung:** Vier weitere Bausteine, alle aus gewöhnlichen Listen und Tabellen, ohne Bild und ohne JavaScript. Jede Klasse wirkt allein (ADR 0024).

| Baustein | Klasse | HTML |
|---|---|---|
| Zyklus | `cycle` | `<ol>`: Kästen mit Pfeilen und einem Rückweg vom letzten zum ersten |
| Pyramide | `pyramid` | `<ol>`: der erste Eintrag ist die Spitze, jede Ebene darunter ist breiter |
| Matrix | `matrix` | `<table>` mit `<caption>` und `<th scope>`: 2×2-Raster aus Kästen, die Köpfe benennen die Achsen |
| Vergleich | `comparison` | `<table>` mit `<caption>` und `<th scope>`: gleich breite Spalten |

**Warum:** Der Text bleibt Text. Screenreader lesen Liste und Tabelle selbst, das Theme färbt sie, und es braucht keine Textalternative. Die Reihenfolge von Zyklus und Pyramide steht in `<ol>`.

**Gestaltung:** Zyklus und Pyramide sind Kästen wie Ablauf und Gruppe (Hintergrund, Schatten, Hervorheben mit `<mark>`); die Zellen der Matrix auch. Die Breite der Pyramidenebenen zählt von unten (bis fünf Ebenen), der Rückweg des Zyklus passt für zwei bis sechs Einträge.

**Regel „Bausteine passend verwenden“:** Zyklus, Pyramide und die Abläufe (`flow-horizontal`, `flow-vertical`) auf einem `<ul>` ergeben einen Hinweis. Die Regel prüfte bisher die früheren deutschen Klassennamen (`ablauf`, `hierarchie`) und griff deshalb nicht mehr; das ist behoben, ebenso die Schreibhilfe für den Agenten.

**Offen:** Diagramme aus Text und aus Daten (Balken, Linien) sowie ein Rahmen mit Langbeschreibung für importierte Diagramme.
