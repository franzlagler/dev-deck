---
status: superseded by ADR 0074
---

# 0046 – No shadow

**Decision:** The theme no longer knows a shadow. The token `shadow` (levels Aus, Sm, Md, Lg), its level choice in the theme editor and all `box-shadow` under boxes, groups, matrix cells, code blocks and callouts are dropped; the charts do not cast one either. Callouts follow the callout style alone (stripe or border).

**Why:** A hard shadow demands special cases everywhere (arrows in the gap, callouts with a border instead of a stripe, charts clipped at the axis) and contributes nothing to legibility.

**Consequences:**

- An existing `shadow` value in a theme is ignored; there is no migration.
- The stripe of the callouts stays an inner `box-shadow` in the CSS: that is the stripe, not a shadow.
- Earlier decisions that mention the shadow (ADR 0041, 0043) apply without it.
