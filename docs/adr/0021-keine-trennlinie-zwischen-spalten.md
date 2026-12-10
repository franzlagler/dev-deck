---
status: accepted
---

# No divider line between columns

Replaces the `Gestaltungsoption` (design option) "Trennlinie" (divider line) for `columns` in ADR 0016; the spacing between the columns remains selectable.

**Why:** The line was attached as a pseudo-element to every child of `columns`. As soon as columns wrapped or contained boxes and callouts, it ended up in the wrong places, and there were hardly any real use cases. Columns separate themselves through spacing, and through `box` where needed.

## Consequences

Themes with `split-divider` lose the setting on load; the bundled theme "Editor" no longer has a divider line.
