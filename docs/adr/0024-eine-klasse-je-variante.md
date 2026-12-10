---
status: accepted
---

# One class per variant, highlighting with `<mark>`

Replaces the combinations `columns` + `wide-left`/`wide-right`, `flow` + `vertical` and the classes `group` and `accent` in ADR 0016. Carries the principle from ADR 0023 over to the whole class system.

**Principle:** Every class works on its own; there are no two classes that only mean something together. If a `Baustein` (building block) has a normal case, it carries the base name and deviations append a suffix. If it has none, the variant is always given.

| Area | Classes |
|---|---|
| Columns | `columns` (equal width, any number, wraps), `columns-2-1`, `columns-1-2` (fixed proportions) |
| Flow | `flow-horizontal`, `flow-vertical` |
| Group | `group-horizontal`, `group-vertical` (new: boxes stacked) |
| Callout | `callout-info`, `callout-success`, `callout-warning`, `callout-error` (ADR 0023) |

**Columns by proportion:** Each digit is a column, its value the proportion, as with `fr` in CSS. A class with digits fixes the number and the ratio and does not wrap. Further splits follow the same scheme, e.g. later `columns-1-2-1` for three columns with a wide middle – instead of new words such as "wide-middle".

**Highlighting with `<mark>`:** There is no class for highlighting. In text, `<mark>` marks a passage; if `<mark>` sits directly in an entry of a flow, a group or a hierarchy, the whole box is highlighted (`li:has(> mark)`). Screen readers announce "highlighted" – the meaning does not hang on color alone (WCAG 1.4.1). The theme styles both in the accent color with text on accent, an already verified contrast pair. Rejected: a class `highlight` or `mark` – it would be pure appearance, and a class named after the element invites confusion (`<span class="mark">` instead of `<mark>`).

## Consequences

When a deck is opened, the old classes are carried over: `columns wide-left` → `columns-2-1`, `columns wide-right` → `columns-1-2`, `flow` → `flow-horizontal`, `flow vertical` → `flow-vertical`, `group` → `group-horizontal`; an entry with `accent` gets its content wrapped in `<mark>`. A single highlighted box (`box accent`) loses the highlight, because `box` has no entry where `<mark>` could color the box. Stylesheet, layouts, elements, class suggestions, reference and agent guidelines know only the new classes.
