# 0048 – Captions of tables and charts

**Decision:** The `<caption>` of every table – ordinary table, matrix, comparison and the table behind a chart – behaves the same:

| Wish | Notation |
|---|---|
| left (default) | nothing, or `class="push-left"` |
| centered | `class="push-center"` on the `<caption>` |
| right | `class="push-right"` on the `<caption>` |
| below the table | `class="push-bottom"` on the `<caption>`, or the `<caption>` is the last element of the table |

**Technique:** For tables the scaffold sets `caption-side: bottom` (for the last child and for `push-bottom`) and the text flow of the caption. For the chart, the app draws the title itself in the SVG and imitates the same: left, centered or right, on top or in a separate strip below the drawing area. It places the title of the donut on the left as with bars; centered only with `push-center`.

**Note:** HTML requires the `<caption>` as the first child of the table. Browsers keep it where it is, though, even at the very end; "when it comes last it is at the bottom" relies on that.

**Also:** `push-left` and `push-center` exist for blocks too (as wide as their content, at the left edge or centered respectively), in addition to `push-right`.
