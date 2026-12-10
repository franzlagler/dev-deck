# 0038 – Internal rules not on the rules page

**Decision:** The rules page and `regeln_lesen` show only rules that users observe and follow themselves. Excluded are:

- **Aufbau der App** (structure of the app): "Bausteine passend verwenden" (use building blocks appropriately) and "Folienart" (slide type). They concern how the app builds its own HTML.
- **Bewegung** (motion): "Bewegung" and "Nichts blitzt" (nothing flashes). The theme has no concept for motion yet; until that is settled, the page says nothing about it.

**What remains:** The checks run unchanged and produce findings. They merely have no link to the rules page. Their titles stay in the catalog for `Regelkatalog.info(kennung:)` but not in `Regelkatalog.alle`. This changes ADR 0034 (the groups "Aufbau der App" and "Bewegung" are dropped).

**Style attributes:** Animation in a `style` attribute is only a "Hinweis" (note), never a `Verstoß` (violation). Fixed colors are governed by ADR 0040.
