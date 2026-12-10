# 0038 – Internal rules not on the rules page

**Decision:** The rules page and `rules_read` show only rules that users observe and follow themselves. Excluded are:

- **Structure of the app**: "Use building blocks fittingly" (use building blocks appropriately) and "Slide type". They concern how the app builds its own HTML.
- **Motion**: "Motion" and "Nothing flashes". The theme has no concept for motion yet; until that is settled, the page says nothing about it.

**What remains:** The checks run unchanged and produce findings. They merely have no link to the rules page. Their titles stay in the catalog for `RuleCatalog.info(identifier:)` but not in `RuleCatalog.all`. This changes ADR 0034 (the groups "App structure" and "Motion" are dropped).

**Style attributes:** Animation in a `style` attribute is only a "Notice" (note), never a violation. Fixed colors are governed by ADR 0040.
