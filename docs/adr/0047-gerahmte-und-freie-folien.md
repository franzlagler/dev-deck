# 0047 – Gerahmte und freie Folien, Agenda als Folienart

**Entscheidung:** Folien sind **gerahmt** oder **frei**. Das ergänzt ADR 0016 (Folienart als Eigenschaft) und ADR 0037 (weniger Vorlagen).

| | Folienart | Wer legt das Layout fest |
|---|---|---|
| **Gerahmt** | Titelfolie, Agenda, Section, Statement | allein das Theme (Ausrichtung, Senkrecht, Größe, Nummern, Hintergrund) |
| **Frei** | Frei (intern `standard`) | das HTML mit Klassen (`columns`, `push-…`); das Theme liefert nur Tokens |

**Agenda als Folienart:** Das HTML ist nur `<h2>Agenda</h2>` und eine gewöhnliche `<ol>`; jeder Punkt ist `<li>Haupttext</li>` oder `<li>Haupttext<p>Unterzeile</p></li>`, die Unterzeile ist optional. Das Gerüst markiert die Liste selbst; im HTML steht keine Klasse. Ältere Slides mit `<ol class="agenda">` werden beim Öffnen zur Folienart Agenda.

**Optionen der Agenda im Theme:**

| Option | Werte |
|---|---|
| Richtung | Senkrecht (Zahl links neben dem Text) oder Waagerecht (Einträge nebeneinander, Zahl über dem Text) |
| Aufzählungszeichen | 1., 01, I., A., –, Eigenes Format |
| Eigenes Format | bis zu 12 Zeichen; `{n}` steht für die Zahl (z. B. `No. {n}`, `// {n}`), ohne `{n}` ein festes Zeichen |
| Größe | Md, Lg, XL, 2XL |
| Farbe, Schrift | wie bisher |

Die Unterzeile steht gedämpft (`--color-text-muted`) unter dem Haupttext.

**Oberfläche:** „Standard“ heißt „Frei“ (englisch „Free“). Die Hilfslinien der Diagramme stehen im Reiter „Diagramme und Tabellen“ (ADR 0045), nicht mehr bei den Vorlagen.

**Theme-Editor:** Unter „Vorlagen“ stehen nur noch die gerahmten Folien: Titelfolie, Agenda, Section, Statement. Die Bereiche „Titel + Inhalt“ und „Zwei Spalten“ entfallen. Ihre Optionen sind **fest vorgegeben** und werden nicht mehr gespeichert oder gelesen: Titel links in 2xl, verschachtelte Listen je Ebene kleiner, Spaltenabstand normal, kein Hintergrundbild des Themes. Ein Bild kann jede Folie weiter als eigenen Hintergrund haben (ADR 0012). Ältere Themes werden unverändert geladen, die Werte dieser Optionen gelten nicht mehr. Die Farbe des Untertitels gehört jetzt zur Titelfolie; auf freien Folien ist der Untertitel immer gedämpft.

**Noch nicht umgesetzt:** Layoutklassen auf gerahmten Folien geben einen Hinweis und wirken dort nicht; `push-*` wird zum vollständigen Satz (`top`, `bottom`, `left`, `right`, `center`).
