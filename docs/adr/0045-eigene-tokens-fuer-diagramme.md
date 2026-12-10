# 0045 – Own tokens and a group of their own for charts

**Decision:** After "Kästen" (boxes), the theme editor gets the group **Diagramme** (charts) with tokens of their own. Without a value of their own they inherit, so that existing themes look the same as before.

| Token | Title in the editor | Applies to | Inherits from |
|---|---|---|---|
| `color-chart-grid` | Hilfslinien | Lines behind the values, lines between the rows of ordinary tables | `color-box-border` |
| `color-chart-border` | Rahmen und Achse | Border of bars, segments and legend, zero line, outer border and header-row line of ordinary tables | `color-box-border` |
| `color-chart-1` … `color-chart-6` | Reihe 1 … 6 | Fill of the series, for the donut one per part | Accent, text, info, success, warning, error |

**Contrast:** The series colors are not fixed in the renderer but come from the tokens. If a theme sets a series color itself, 3 : 1 against the background applies to it (WCAG 1.4.11) and 4.5 : 1 for the text on it (values in stacked bars, in the background color). Inherited series colors are already covered through accent, text, info … The border of the charts needs no pair of its own: every value is labeled directly, the fill carries the meaning.

**The shape of the grid lines** (Keine, Punkte, Striche, Durchgezogen) stays a Gestaltungsoption (design option) of the Vorlagen (layouts) in the Diagramme area (ADR 0043), because it is a choice and not a value.

**Sample slides** of the group: a bar chart with three series and a donut with six parts, so that all series colors are visible.

**Tables:** Ordinary tables use the same tokens: outer border and the line under the column headers in `color-chart-border` with `--border-width`, the lines between the rows in `color-chart-grid` with `--line-width`. The matrix (a Baustein (building block) made of boxes) gets no table border.

**Look of the tables:** They are rounded like the boxes (`--radius`), with the border from `color-chart-border` and solid row lines in `color-chart-grid` (the shape of the grid lines from ADR 0043 applies only to charts). All header cells are in accent with text on accent: column headers at the top, row headers in the left header column (a calm experiment with a gray surface was less clear). Every column header cell has the table's border at the bottom (at least at line width, so that the line between two header rows does not vanish in themes without a border), also between several header rows; the row headers are delimited on the right by the border, with lines of the same color between them. The empty corner cell of a header row is in accent with a border at the bottom and right (on the right at least at line width, so that the vertical line is not missing with two header rows in themes without a border), so that the header block holds together. The four corner cells round themselves (radius minus border width), because clipping by the table border alone does not take effect everywhere in the preview. In the matrix, which consists of individual boxes, column and row headers are boxes in accent with border and radius like their cells, the corner cell stays empty, and it gets no table border.
