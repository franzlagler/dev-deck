# 0043 – Hilfslinien der Diagramme im Theme

**Entscheidung:** Das Theme bekommt einen Bereich „Diagramme“ mit der Option **Hilfslinien**: Keine, Punkte, Striche oder Durchgezogen. Standard ist Punkte. Alles andere an den Hilfslinien folgt den Tokens des Themes, es gibt dafür keine weiteren Einstellungen.

| Eigenschaft | Quelle |
|---|---|
| Stärke | `--line-width` |
| Farbe | `--color-chart-grid` (ADR 0045; erbt von `--color-box-border`) |
| Enden | `--radius`: null = eckig (`butt`), sonst rund (`round`) |
| Abstände | aus der Stärke abgeleitet |
| Form | Option „Hilfslinien“ |

**Formen:** Punkte sind bei rundem Radius ein Strich der Länge null mit runder Kappe (ein Punkt vom Durchmesser der Linienstärke, Abstand vierfach), bei Radius null ein Quadrat der Linienstärke (Abstand dreifach). Striche sind dreifach so lang wie die Stärke, mit vierfachem Abstand. Durchgezogen ist eine volle Linie. Keine blendet die Hilfslinien aus; die Nulllinie bleibt.

**Warum aus dem Radius:** SVG kennt bei Linienenden nur eckig und rund, keinen Radius dazwischen. Ein Theme mit Radius null ist damit überall eckig, eines mit Radius überall rund, bei Balken, Legende, Markern und Hilfslinien.

**Kontrast:** Solange jeder Wert direkt beschriftet ist, sind die Hilfslinien nur Orientierung und fallen nicht unter WCAG 1.4.11. Eine Option „Werte nur beim Fokus beschriften“ würde sie nötig machen; dann bräuchte `--color-box-border` ein Kontrastpaar. Diese Option gibt es noch nicht.

**Noch offen** (ADR 0042): Palette (Akzent oder bunt), Muster als zweites Merkmal, Beschriftung der Werte, Linienform (gerade oder weich).

## Nachtrag

- Die Stärke der Hilfslinien ist auf 2 px gedeckelt (`min(var(--line-width), 2px)`): Eine dicke Linienstärke des Themes ließe sie die Achsenbeschriftung erdrücken.
- Die Segmente des Donuts folgen ebenfalls dem Radius des Themes (runde Ecken, Lücke bleibt); bei Radius null bleiben sie eckig.
- Rahmen von Balken, Segmenten und Legende sowie die Nulllinie haben den Rahmen der Kästen (`--color-box-border`), die Stärke der Rahmen ist `--border-width`; die Nulllinie liegt über den Balken.
