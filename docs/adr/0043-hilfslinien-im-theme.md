# 0043 – Grid lines of charts in the theme

**Decision:** The theme gets a "Diagramme" (charts) section with the option **Hilfslinien** (grid lines): Keine (none), Punkte (dots), Striche (dashes) or Durchgezogen (solid). The default is Punkte. Everything else about the grid lines follows the theme's tokens; there are no further settings for them.

| Property | Source |
|---|---|
| Width | `--line-width` |
| Color | `--color-chart-grid` (ADR 0045; inherits from `--color-box-border`) |
| Ends | `--radius`: zero = square (`butt`), otherwise round (`round`) |
| Spacing | derived from the width |
| Shape | option "Hilfslinien" |

**Shapes:** With a round radius, dots are a stroke of length zero with a round cap (a dot whose diameter is the line width, spacing four times that); with radius zero they are a square of the line width (spacing three times). Dashes are three times as long as the width, with four times the spacing. Solid is a full line. Keine hides the grid lines; the zero line stays.

**Why from the radius:** For line ends, SVG knows only square and round, nothing in between for a radius. A theme with radius zero is therefore square everywhere, one with a radius is round everywhere: bars, legend, markers and grid lines.

**Contrast:** As long as every value is labeled directly, the grid lines are only orientation and do not fall under WCAG 1.4.11. An option "label values only on focus" would make them necessary; `--color-box-border` would then need a contrast pair. This option does not exist yet.

**Still open** (ADR 0042): palette (accent or colorful), pattern as a second distinguishing feature, labeling of values, line shape (straight or smooth).

## Addendum

- The width of the grid lines is capped at 2 px (`min(var(--line-width), 2px)`): a thick line width in the theme would let them overwhelm the axis labels.
- The segments of the donut also follow the theme's radius (rounded corners, the gap stays); with radius zero they stay square.
- Borders of bars, segments and legend as well as the zero line have the border of the boxes (`--color-box-border`); the border width is `--border-width`; the zero line lies above the bars.
