---
status: accepted
---

# Slide type as a property, lean class system

Replaces in ADR 0009 the assumption that layouts (Vorlagen) such as title slide, section and statement appear as classes in the slide's HTML.

**Slide type (Folienart):** Whether a slide is a standard slide, title slide, section or statement is a property of the slide – like its background (ADR 0012), not a class in the HTML. The HTML contains only the content; the scaffold wraps it itself in `<div class="title-slide">` etc. This way the slide type can be switched without rebuilding the HTML, nesting errors are ruled out, and the agent sets it through a tool of its own (`folienart_setzen`). The classes `title-slide`, `section` and `statement` are internal; if they appear by hand in the HTML, that is a finding (rule 15). Older decks are adopted on opening: the outer wrapper becomes the property.

**Classes:** Few base classes with few modifiers, similar to Tailwind but with far fewer possibilities:

| Area | Classes |
|---|---|
| Layout | `columns`, `columns-2-1`, `columns-1-2` (ADR 0024) |
| Surfaces | `box`, `callout-info` / `-success` / `-warning` / `-error` (ADR 0023) |
| Building blocks (Bausteine) | `flow-horizontal`, `flow-vertical`, `group-horizontal`, `group-vertical`, `hierarchy` (ADR 0024) |
| Lists and titles | `agenda` (`subtitle` is dropped, ADR 0022) |
| Modifiers | `muted`, `visually-hidden`, `push-bottom` (pushes an element and everything after it to the bottom edge of the slide or column – look only, the reading order remains), `push-right` (as wide as the content, at the right edge; with `push-bottom` bottom right) |

`columns` replaces `split-50-50`, `split-33-66`, `split-66-33` and `tiles`: directly under the title it fills the height, with many elements it wraps. `box` replaces `surface`; whether a box has a border is set by the theme (`--color-box-border`, `--border-width`), not by the slide. Older classes are renamed on opening.

**Full width:** There is no class for width. Everything that carries text or structure – paragraphs, lists, boxes, callouts, code, building blocks, tables – uses the full width of its area; images and videos keep their natural size and fit in. Something becomes narrower only via `columns`.

## Consequences

The design options (Gestaltungsoptionen) "Zwei Spalten" (spacing, divider line) apply to `columns`. The insert window, the layouts and the agent use only the new vocabulary. Earlier `surface` boxes receive the theme's border.
