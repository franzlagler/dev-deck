---
status: accepted (section "Hintergrundbilder" replaced by ADR 0012; "Text auf Hintergrundbild" replaced by ADR 0029)
---

# Themes define design options (Gestaltungsoptionen), no CSS of their own

Besides the tokens, a theme also determines how the layouts (Vorlagen) look – similar to the slide master in Keynote. The boundary: **A theme may define everything that can be described as a choice among a few possibilities and uses only tokens; nothing that needs free values, its own CSS or its own HTML.** Such choices are called `Gestaltungsoptionen` (design options), for example background (background color, surface, accent), alignment, title size, style of the list markers (`1.`, `01`, `–`), color of the subtitle or the spacing in layouts. The only exception to pure choice is a short custom character (at most three characters, without CSS special characters) as the list marker of the agenda: it is pure decoration, is not read aloud, and color and font still come from tokens. If a design is missing, a new design option is added – as with the growing token schema; if it is missing in a theme, its default value applies.

Rejected: free CSS per layout in the theme (the rule set would have to check arbitrary CSS, contrasts would no longer be guaranteed) and themes with their own layouts including HTML (the slide content would depend on the theme, a theme change could break slides, the agent would need different classes per theme).

Background images do not belong in the theme but in the slide: `<img class="background" src="medien/…" alt="">`, edge to edge behind the content. Background images exist on title slide and section; contrast remains guaranteed, in one of two ways (design option "Text auf Hintergrundbild"): **box** – the text sits on a surface in the layout's surface color, that is, a checked color pair; or **veil** – the surface color lies over the image semi-transparently, and the app chooses the opacity so that the text keeps its minimum contrast even in the worst case (image at that spot pure white or pure black). A weaker, freely selectable veil does not exist. (Added with slice 16; originally only the box was planned.) (Background videos are rejected, see ADR 0014: videos exist only as an element.)

## Consequences

Every combination of design options must be checkable by the rule set; an option that creates a new color pair (e.g. numbers in accent color on the background) brings its contrast pair with it. A theme change never changes the HTML of a slide.
