# 0042 – Charts from tables

**Decision:** Bar, line and donut charts (`Diagramm`e) have an ordinary table in the slide as their source. When displayed and in the HTML export, the scaffold draws an SVG from it in the theme's colors and hides the table only visually (`visually-hidden`). For screen readers the table remains the text alternative; the SVG is hidden from them (`aria-hidden`). The slide itself contains neither SVG nor colors.

**Classes** (one per variant, ADR 0024), on `<table>`:

| Class | Chart |
|---|---|
| `chart-bar` | bars, vertical, grouped |
| `chart-bar-horizontal` | bars, horizontal |
| `chart-bar-stacked` | bars, stacked (only values from zero up) |
| `chart-line` | lines, one line per column with its own marker – withdrawn for now (ADR 0044) |
| `chart-donut` | donut, one column, at most six parts above zero |

**Source:** `<caption>` as the title; first row: empty corner cell and the names of the series as `<th scope="col">`; every further row: name of the category as `<th scope="row">` and one number per series. Numbers follow the notation of the deck's language ("1.234,5" or "1,234.5"); `%` and currency signs are dropped.

**Accessibility:**
- Every value is labeled directly, also in the donut (name and percent); no legend to match against. Several series additionally have a legend, lines their own markers (circle, square, triangle, diamond).
- Colors only as theme tokens (`--color-accent`, `--color-text`, `--color-info` …), never fixed values.
- The `Textfassung` (text version) shows the table visibly, without SVG.

**Look from the tokens:** The SVG uses the slide's pixels as its measure (width 1728 px) so that tokens apply directly: font from `--font-body` and the `Typo-Skala` (type scale; `--size-sm`), lines from `--line-width`, border and guide lines from `--color-box-border`, corners from the theme's `--radius` (the bars round the end, never beyond half the width). Guide lines are dashed and quiet. Lines are smooth (monotone curve) and, with a single series, have a light fill; several series carry their name at the end of the line instead of a legend. The donut has a narrow ring with the total in the center, the largest part is labeled more strongly.

**Rule "Diagramme" (Hinweis):** The table cannot be drawn (a cell without a number, uneven rows), donut with negative values or more than six parts, stacked bars with negative values, more than 24 values. A table without header cells remains a `Verstoß` of the rule "Tabellenköpfe" (table headers). If a table cannot be drawn, it stays visible as an ordinary table.

**Theme:** The area "Diagramme" with the option guide lines (Hilfslinien) is in ADR 0043. Still open: palette (accent or colorful), pattern as a second feature, labeling of the values (always or only focus) and the line shape (straight or smooth).

**Not included:** Pie, area and scatter charts; charts from text (flow, sequence) and a frame with a long description for imported images.

**Arrangement:** `push-bottom` and `push-right` on the table act on the visible chart: the scaffold puts them on the `<div class="chart">` and takes them off the hidden table. The title is flush with the content (left for bars, whose axis labeling gets only as much space as it needs; centered for the donut).
