---
status: accepted
---

# Vollbild as a layout

**What:** A new `Vorlage` (layout) "Vollbild" (English "Full screen") shows an image edge to edge across the whole slide. The HTML is ordinary, with a class on the figure:

```html
<h1 class="visually-hidden">Moodboard</h1>
<figure class="fullscreen">
  <img src="medien/moodboard.jpg" alt="…">
  <figcaption>Abb. 1 – Farben und Formen der App</figcaption>
</figure>
```

The image is **content**, not decoration: it has a `Textalternative` (text alternative, rule 3) and appears in the text version. In this it differs from the `Hintergrundbild` (background image, ADR 0015), which is always decorative. The `Folientitel` is there only for screen readers – the image is the statement. A caption, if present, sits at the bottom left in a box in the theme's background and text color, that is, a verified color pair; there is no text directly on the image. The image fills the slide and is cropped at the edge for this (`object-fit: cover`).

**Why as a layout with a class and not as a `Folienart`:** The `Folienart` (slide type) controls a wrapper around text (title slide, section, statement). A full image is merely a differently styled figure; as a class it remains ordinary HTML that the agent can write, and switching the slide type destroys nothing. Rejected: using the background image for this – it deliberately has no text alternative.

## Consequences

When creating one, the app asks for the image, text alternative, title and optional caption. An image mosaic (several images as tiles) is deferred for now; several images can be arranged with `columns`, without cropping.
