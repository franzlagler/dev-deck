---
status: accepted (images in the theme replaced by ADR 0028; veil on content slides replaced by ADR 0029; image in the theme for statement and agenda replaced by ADR 0053)
---

# Background image on all slide types

Replaces the restriction "background image only on title slide and section" from ADR 0012 (and ADR 0009).

A background image is possible on every slide type (Folienart) – in the theme per layout (Vorlage) and on the individual slide. Contrast remains guaranteed:

- **Title slide, section, statement**: the text is gathered in the layout. The design option (Gestaltungsoption) "Text auf Hintergrundbild" secures contrast: **box** or **veil** (opacity computed for the worst case). For this, statement gets the fill "image" like title slide and section.
- **All other slides** (title + content, two columns, agenda …): the text is distributed across the whole slide, a box would not work. Over the image there is always a **veil over the whole slide** in the background color. Its opacity keeps text, muted text and links at 4.5 : 1, headings and lines at 3 : 1, and the accent color, where the design uses it as a text color, at 4.5 : 1 – even if the image is pure white or pure black at some spot. In the theme, these layouts get the option "Hintergrundbild: Ohne | Bild" (background image: none | image).

On slides with a lot of text, the image thus remains a delicate texture (veil mostly 80–90 %). A weaker, freely selectable veil is rejected, it would not guarantee contrast. As before, each slide chooses its image itself; if the theme provides an image and the slide has none, editing shows the placeholder image, presentation and export the background color.

## Consequences

Rule 12 no longer reports "image only on title slide or section". The agent may set an image on any slide.
