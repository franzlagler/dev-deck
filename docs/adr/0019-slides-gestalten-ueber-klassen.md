---
status: accepted
---

# Styling slides through classes, tokens are internal

Supplements ADR 0016 (class system) and ADR 0018 (size steps).

**Classes are the slide's interface.** Whoever writes a slide – by hand or as an agent – styles through classes: `size-*` for sizes, `muted` for muted text, `box` for surfaces, `callout` with a variant for callouts, `accent` for highlighted boxes and steps, `columns` for columns. Inline SVG is colored via `currentColor` and inherits the color from text or class.

**Tokens belong to the theme.** `--color-*`, `--size-*`, `--space-*` and the remaining tokens are the building blocks from which scaffold and design make the look. The theme editor shows them with title and description instead of their name; the agent's instructions no longer name tokens.

**`var(--…)` in a slide is tolerated, not promoted.** It is not a finding (Befund): existing decks stay valid, and a developer keeps an escape hatch for special cases. Rule 10 remains unchanged – fixed colors are still a finding, colors via tokens are not. Rejected: `var(--…)` as a finding – stricter, but without a gain in accessibility, and the escape hatch would be lost.

**Why:** A token name is an implementation detail of the theme. Classes are shorter, checkable and stay stable when the token schema changes; a slide with classes looks right in every theme.

## Consequences

The tool description `theme_lesen` no longer delivers a usage per token but the size classes with their pixel values. Where slides have so far needed tokens without a class existing (e.g. accent color for text), a class together with a contrast pair is created when needed.
