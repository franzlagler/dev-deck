---
status: accepted (check as a note and the choice of readability supplemented by ADR 0030)
---

# Soften image, box as a class, checked text on images

Replaces in ADR 0009 the `Gestaltungsoption` "Text auf Hintergrundbild" (text on background image; box or veil) and the sentence "There is no weaker, freely selectable veil", and in ADR 0015 the always-present veil on content slides.

Image and text are two separate decisions:

**Soften image** (concerns the image): Per area, the theme determines whether the veil lies over a background image – on (default) or off. A slide can override this. When on, the veil lies over it in the background color, its opacity still computed for the worst case; a freely selectable, weaker veil remains rejected. When off, the image stands unchanged.

**Title in a box** (concerns the text): On title slide, section and statement, the box is no longer an option of the theme but the class `box` on the slide's text – on the `<hgroup>` or on a `<div class="box">` around kicker and title. Surface, border, corners and shadow come from the theme; text on surface is a verified color pair. A theme never writes HTML (ADR 0009), so there is no box as a theme default; the inspector sets or removes the class.

**Text on an unchanged image:** Without softening and without a box, the app checks the text against the image. It scales the image down to at most 320 px – fine enough that text or patterns in the image do not blur into a medium gray –, leaves out the least favorable 2 % of pixels as noise and measures the worst contrast in the area where the text sits (from alignment and vertical position of the layout; for content slides the whole image) – 4.5 : 1 is required. If it falls short, that is a `Befund` (finding; rule 16) with three ways out: soften image, title in a box, a different text color. The app never switches silently.

**Text color on image:** Light, Dark or Automatic – Light and Dark are the lighter or darker of the theme's text and background colors, Automatic takes the one that does better on the image. On the image, title, subtitle and kicker are in this one color; boxes on the slide keep their colors. Default per area in the theme, overridable per slide.

## Consequences

Existing themes with "box" or "veil" get "soften image: on"; slides that previously stood in a box now show the veil until "title in a box" is set.
