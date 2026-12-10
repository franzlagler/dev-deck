---
status: accepted
---

# Size steps (Größenstufen) instead of heading sizes

Replaces ADR 0010 in the naming of the sizes and in the title sizes of the design; the calculation model of base size and ratio remains.

**Size steps:** The type scale (Typo-Skala) provides steps in T-shirt sizes with at least two characters each, no longer sizes for heading levels. A size belongs to no HTML element: a small `<h2>` or a large number in a `<p>` are equally correct.

| Step | Calculation | Default theme |
|---|---|---|
| `sm` | base size ÷ ratio, never below 24 px | 30 px |
| `md` | base size | 40 px |
| `lg` | × ratio | 53 px |
| `xl` | × ratio² | 71 px |
| `2xl` | × ratio³ | 95 px |
| `3xl` | × ratio⁴ | 126 px |
| `4xl` | × ratio⁵ | 169 px |

Slides use the class `size-<step>`; the token `--size-<step>` behind it is internal (ADR 0019). The class sets font size and line height (from `lg` on those of the headings). There is no step below `sm`: text on slides stays readable from a distance. Which step an element gets (body text `md`, `<h3>` `lg`, `<h2>` `xl`, `<h1>` `2xl`) is determined by the scaffold, not the theme.

A size class changes only the look, never the structure: a `<p class="size-2xl">` is not a heading for screen readers. Structure comes from `<h1>`–`<h3>` (WCAG 1.3.1); this is stated in the agent's instructions.

**Ratio:** The choice is named after its effect instead of musical intervals: Dezent (subtle) 1.2 · Ausgewogen (balanced) 1.25 · Deutlich (distinct) 1.333 · Kräftig (strong) 1.5.

**Title sizes of the design:** Title slide, title + content, section and statement choose their title size as step `2xl`, `3xl` or `4xl` instead of as a factor on the slide title (Folientitel). `4xl` exists so that "very large" stays on the scale. Subtitle and kicker grow along step by step.

**Adoption:** `--size-text`, `--size-h3`, `--size-h2` and `--size-h1` are dropped without an alias. When a deck is opened, they become `--size-md`, `--size-lg`, `--size-xl` and `--size-2xl` in slides (in tags and `<style>`); title sizes `m`, `l`, `xl` in themes become `2xl`, `3xl`, `4xl`.

## Consequences

Titles with size "Groß" (large) or "Sehr groß" (very large) shift slightly, because they sit on the scale instead of at × 1.3 and × 1.6; at ratio 1.5, `4xl` becomes clearly larger than the previous "very large". Spacings stay as they are for now (`--space-slide`, `--space-block`, `--space-gap`).
