# 0044 – Line chart withdrawn for now

**Decision:** The line chart (`chart-line`) from ADR 0042 is dropped for now. Charts are bars (vertical, horizontal, stacked) and donut. The gallery, the class catalog, the rule "Diagramme" and the hints for the agent no longer know `chart-line`.

**Why:** The line needs decisions of its own (line shape straight or smooth, markers, labeling of the ends, colors of the series) that should be settled together with the theme's tokens. Until then, better fewer charts that fit the theme cleanly.

**Consequences:**

- A table with `chart-line` is no longer drawn but stays visible as an ordinary table. There is no migration, because the chart was never released.
- ADR 0042 otherwise applies unchanged; its table of classes mentions `chart-line` only as withdrawn.
