# 0041 – Cycle, matrix, pyramid and comparison

**Decision:** Four further `Baustein`e (building blocks), all made of ordinary lists and tables, without images and without JavaScript. Every class works on its own (ADR 0024).

| Building block | Class | HTML |
|---|---|---|
| Zyklus (cycle) | `cycle` | `<ol>`: boxes with arrows and a return path from the last to the first |
| Pyramide (pyramid) | `pyramid` | `<ol>`: the first entry is the apex, each level below is wider |
| Matrix | `matrix` | `<table>` with `<caption>` and `<th scope>`: 2×2 grid of boxes, the headers name the axes |
| Vergleich (comparison) | `comparison` | `<table>` with `<caption>` and `<th scope>`: equally wide columns |

**Why:** The text stays text. Screen readers read list and table themselves, the theme colors them, and no text alternative is needed. The order of cycle and pyramid is stated in `<ol>`.

**Design:** Cycle and pyramid are boxes like flow and group (background, shadow, highlighting with `<mark>`); so are the cells of the matrix. The width of the pyramid levels counts from the bottom (up to five levels); the cycle's return path fits two to six entries.

**Rule "Bausteine passend verwenden" (use building blocks appropriately):** Cycle, pyramid and the flows (`flow-horizontal`, `flow-vertical`) on a `<ul>` produce a Hinweis. The rule previously checked the former German class names (`ablauf`, `hierarchie`) and therefore no longer took effect; this is fixed, as is the writing aid (`Schreibhilfe`) for the agent.

**Open:** Charts from text and from data (bars, lines) as well as a frame with a long description for imported charts.
