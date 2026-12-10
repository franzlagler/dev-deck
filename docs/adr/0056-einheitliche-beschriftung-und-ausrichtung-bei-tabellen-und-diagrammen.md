# 0056 – Einheitliche Beschriftung und Ausrichtung bei Tabellen und Diagrammen

**Entscheidung:** Ergänzt ADR 0048 und 0042.

1. **Eine Beschriftung für alle.** Die `<caption>` jeder Tabelle (normal, Matrix, Vergleich) sieht aus wie der Titel der Diagramme: klein (`size-sm`), fett, in der Überschriftenfarbe.
2. **Alles beginnt links.** Der Donut ist nicht mehr so breit wie die Folie, sondern so breit wie Ring und Beschriftungen. Er sitzt links unter seiner Beschriftung; `push-center` und `push-right` an der Tabelle verschieben ihn wie jeden Block. Balken füllen weiter die Breite.
3. **Gesamtwert aus `<tfoot>`.** Der Donut zeigt in der Mitte nur dann einen Gesamtwert, wenn die Tabelle eine `<tfoot>`-Zeile hat: Der Wert der Zelle steht groß, der Zeilenkopf klein darunter. Beides ist freier Text („20 Mio. €“, „100 %“). Die Fußzeile ist keine Kategorie, die Anteile bleiben die der übrigen Zeilen. Bei Balken wird sie ignoriert.
4. **Matrix.** Der Zellabstand der Matrix reicht bis an den Tabellenrand; die Tabelle ragt deshalb um ihn hinaus, und die Beschriftung rückt um ihn ein. So steht sie über der ersten Spalte, und die Zellen schließen mit dem Inhalt der Folie ab.
5. **Diagramme schneiden nicht ab.** Das SVG zeigt Überstand (`overflow: visible`): Der Rahmen der Legendenkästchen am linken Rand liegt zur Hälfte außerhalb der Zeichnung.

**Warum:** Beschriftungen waren je nach Element verschieden gestaltet (Diagramm fett und klein, Tabelle normal und größer), und der Donut saß als Einziger mittig, während seine Beschriftung links stand. Der Gesamtwert wurde immer berechnet, auch wo er nichts aussagt (Prozentwerte: „100 Gesamt“).

**Warum `<tfoot>` und keine Klasse:** Der Gesamtwert ist ein Wert, kein Stil, und gehört in die Daten. Die Fußzeile ist die HTML-übliche Stelle dafür. Die Tabelle bleibt die Textalternative des Diagramms, ein Screenreader liest den Gesamtwert dort mit.

**Folgen:** Bestehende Decks mit Donut zeigen den Gesamtwert nicht mehr, bis sie eine `<tfoot>`-Zeile bekommen. Die Legende (ADR 0042) bleibt unverändert: Sie ist nur Zeichnung, das SVG ist für Screenreader ausgeblendet, die Zuordnung steht in der Tabelle.
