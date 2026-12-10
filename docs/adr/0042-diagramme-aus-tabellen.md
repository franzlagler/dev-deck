# 0042 – Diagramme aus Tabellen

**Entscheidung:** Balken-, Linien- und Donutdiagramme haben als Quelle eine gewöhnliche Tabelle in der Folie. Beim Anzeigen und im HTML-Export zeichnet das Gerüst daraus ein SVG in den Farben des Themes und blendet die Tabelle nur visuell aus (`visually-hidden`). Für Screenreader bleibt die Tabelle die Textalternative; das SVG ist für sie ausgeblendet (`aria-hidden`). Die Folie selbst enthält weder SVG noch Farben.

**Klassen** (eine je Variante, ADR 0024), an `<table>`:

| Klasse | Diagramm |
|---|---|
| `chart-bar` | Balken, senkrecht, gruppiert |
| `chart-bar-horizontal` | Balken, waagerecht |
| `chart-bar-stacked` | Balken, gestapelt (nur Werte ab null) |
| `chart-line` | Linien, je Spalte eine Linie mit eigener Markierung – vorerst zurückgenommen (ADR 0044) |
| `chart-donut` | Donut, eine Spalte, höchstens sechs Teile über null |

**Quelle:** `<caption>` als Titel; erste Zeile: leere Eckzelle und die Namen der Reihen als `<th scope="col">`; jede weitere Zeile: Name der Kategorie als `<th scope="row">` und je Reihe eine Zahl. Zahlen folgen der Schreibweise der Sprache des Decks („1.234,5“ oder „1,234.5“); `%` und Währungszeichen fallen weg.

**Barrierefreiheit:**
- Jeder Wert ist direkt beschriftet, auch beim Donut (Name und Prozent); keine Legende zum Abgleichen. Mehrere Reihen haben dazu eine Legende, Linien eigene Markierungen (Kreis, Quadrat, Dreieck, Raute).
- Farben nur als Theme-Tokens (`--color-accent`, `--color-text`, `--color-info` …), nie feste Werte.
- Die Textfassung zeigt die Tabelle sichtbar, ohne SVG.

**Aussehen aus den Tokens:** Das SVG hat die Pixel der Folie als Maß (Breite 1728 px), damit Tokens direkt gelten: Schrift aus `--font-body` und der Typo-Skala (`--size-sm`), Linien aus `--line-width`, Rahmen und Hilfslinien aus `--color-box-border`, Ecken aus `--radius` des Themes (die Balken runden das Ende, nie über die halbe Breite). Hilfslinien sind gestrichelt und leise. Linien sind weich (monotone Kurve) und haben bei einer einzelnen Reihe eine leichte Fläche; mehrere Reihen tragen ihren Namen am Linienende statt einer Legende. Der Donut hat einen schmalen Ring mit dem Gesamtwert in der Mitte, der größte Teil ist stärker beschriftet.

**Regel „Diagramme“ (Hinweis):** Die Tabelle lässt sich nicht zeichnen (eine Zelle ohne Zahl, ungleiche Zeilen), Donut mit negativen Werten oder mehr als sechs Teilen, gestapelte Balken mit negativen Werten, mehr als 24 Werte. Eine Tabelle ohne Kopfzellen bleibt ein Verstoß der Regel „Tabellenköpfe“. Lässt sich eine Tabelle nicht zeichnen, bleibt sie als gewöhnliche Tabelle sichtbar.

**Theme:** Der Bereich „Diagramme“ mit der Option Hilfslinien steht in ADR 0043. Noch offen: Palette (Akzent oder bunt), Muster als zweites Merkmal, Beschriftung der Werte (immer oder nur Fokus) und die Linienform (gerade oder weich).

**Nicht dabei:** Torte, Fläche und Streudiagramm; Diagramme aus Text (Ablauf, Sequenz) und ein Rahmen mit Langbeschreibung für importierte Bilder.

**Anordnung:** `push-bottom` und `push-right` an der Tabelle wirken auf das sichtbare Diagramm: Das Gerüst setzt sie auf den `<div class="chart">` und nimmt sie von der versteckten Tabelle. Der Titel steht bündig mit dem Inhalt (links bei Balken, deren Achsenbeschriftung nur so viel Platz bekommt, wie sie braucht; mittig beim Donut).
