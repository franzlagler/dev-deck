---
status: accepted
---

# Readability on images as one choice, check only as a note

Supplements ADR 0029. Replaces in it the sentence that the app "checks the text against the image" and reports a `Befund` with a concrete contrast value, with a note to check for yourself.

**One choice instead of three settings.** In the inspector of a slide with a background image, "Lesbarkeit" (readability) appears as one selection of tiles: *Abgeschwächt* (softened), *Hell auf Bild* (light on image), *Dunkel auf Bild* (dark on image) and – only on title slide, section and statement – *Im Kasten* (in a box). Nothing new is stored: the choice rests on "soften image", "text color on image" and the class `box` (ADR 0029). What matches the theme stays empty so the slide keeps following the theme. If the slide deviates, the inspector shows that and offers a reset.

**Automatic** is no longer a tile; it remains as a default in the theme and is mapped on the slide to the computed light or dark color. The choice goes to the color that is readable on the larger part of the image in the text area (share of the area with at least 4.5 : 1); only on a tie does the worst point decide.

**The check no longer dictates anything.** The app does not know exactly where the text stands on the slide; it estimates the area from alignment and position of the layout. A `Befund` (rule 16) therefore claims no measured value and does not claim the text is unreadable: it says that the image varies greatly in brightness and asks you to check for yourself. On the unchanged image the note "Check yourself whether the text is easy to read on the image." always appears; readability is guaranteed only when softening.

Rejected: measuring the actual text positions from the rendered layout. That would be the only reliable check, but it would require layout data in the `Regelwerk` (rule set; the core does not know WebKit), a re-measurement on every change and would make the agent's path asynchronous.

## Consequences

Slides that, before this decision, had "soften: off" with "text color: like the theme" show the tile of the computed color. The message of rule 16 no longer contains a contrast value.
