---
status: accepted
---

# No vertical lines between the columns

Changes ADR 0062 and 0065.

**Decision:** The token `table-lines-vertical` is dropped. Tables no longer have vertical lines between the columns. What remains are the thick header line below the header row and the thick line after the row header; it runs through the first header cell so that it does not break off in the header row. `table-lines-weight` stays.

**Why:** The thin lines and the thick main lines changed weight at the header row and looked cut off. Spacing separates the columns, and the header line gives the table order.

**Consequences:** An old deck with `table-lines-vertical` in its theme keeps the value unused; it has no effect. The theme editor no longer shows the option.
