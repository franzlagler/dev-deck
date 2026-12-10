---
status: accepted (replaces ADR 0046)
---

# Shadow offset for boxes

Replaces ADR 0046 "Kein Schatten", which removed the shadow from the theme.

**Decision:** The theme gets a token `shadow-offset` (offset in px, 0 to 16, default 0 = no shadow) in the group "Kästen", called "Schattenversatz" in the editor. It is not a soft shadow as in 0046 (steps Aus, Sm, Md, Lg), but a **hard** one: the same outline, shifted to the lower right, without blur, in the border color (`--color-box-border`). There is no separate shadow color.

**Where it applies:** Boxes of flows and groups, nodes of the hierarchy, `box`, cycle, pyramid and matrix (header and data cells, not empty cells) in the border color of the boxes. Code blocks cast it in the color of their border (`--color-code-border`). Callouts in the style "Rahmen" cast it in the color of their variant (info, success, warning, error); with the stripe and with "Ohne" it stays at `box-shadow: none` or the stripe as an inner shadow, respectively. **Not:** tables and charts.

**Why:** A theme with thick borders and a hard offset (Use Case theme) needs it; the offset cannot be replaced without an addition. The special cases because of which 0046 dropped the shadow stay small, because it applies only in a few places.

**Special cases that are solved by this:**

- **Arrows in the gap:** The arrow of a flow or cycle starts behind the shadow and becomes shorter by the offset (`left`/`top` plus, `width`/`height` minus `shadow-offset`). A test checks that for all bundled themes twice the offset fits into the gap (`space-gap`).
- **Callouts with a border:** They get the shadow instead of `box-shadow: none`.
- **Charts:** They cast none; the axes are not cut off.

**Consequences:** Themes without the value stay unchanged (0 px, a shadow without offset is invisible). The token has no migration.
