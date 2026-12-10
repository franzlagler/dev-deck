# 0056 – Uniform captions and alignment for tables and charts

**Decision:** Supplements ADR 0048 and 0042.

1. **One caption for all.** The `<caption>` of every table (normal, matrix, comparison) looks like the title of the charts: small (`size-sm`), bold, in the heading color.
2. **Everything starts at the left.** The donut is no longer as wide as the slide but as wide as ring and labels. It sits at the left under its caption; `push-center` and `push-right` on the table move it like any block. Bars still fill the width.
3. **Total from `<tfoot>`.** The donut shows a total in the middle only if the table has a `<tfoot>` row: the cell's value is large, the row header small below it. Both are free text ("20 Mio. €", "100 %"). The footer row is not a category; the shares stay those of the other rows. For bars it is ignored.
4. **Matrix.** The matrix's cell gap extends to the table edge; the table therefore protrudes by it, and the caption is indented by it. That way it sits above the first column, and the cells line up with the slide's content.
5. **Charts do not clip.** The SVG shows overflow (`overflow: visible`): the border of the legend squares at the left edge lies half outside the drawing.

**Why:** Captions were styled differently depending on the element (chart bold and small, table normal and larger), and the donut was the only one centered while its caption stood at the left. The total was always computed, even where it says nothing (percentages: "100 Gesamt").

**Why `<tfoot>` and not a class:** The total is a value, not a style, and belongs in the data. The footer row is the usual place in HTML for it. The table stays the text alternative of the chart, a screen reader reads the total there too.

**Consequences:** Existing decks with a donut no longer show the total until they get a `<tfoot>` row. The legend (ADR 0042) stays unchanged: it is only drawing, the SVG is hidden from screen readers, the mapping is in the table.
