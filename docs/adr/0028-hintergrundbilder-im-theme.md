---
status: accepted
---

# Background images in the theme, slide takes precedence

Replaces in ADR 0015 "As before, each slide chooses its own image; if the theme provides an image and the slide has none, editing shows the placeholder image, presenting and export show the background color" and in ADR 0009 the sentence that background images do not belong in the theme.

**What:** A theme can bring its own image for each area with background "image" (title slide, section, statement, title + content, two columns, agenda). A slide without its own background shows this image – in editing, presenting and export. If the slide chooses its own image (or a color, a gradient) in the inspector, that applies; "Bild des Themes" (theme image) returns to the default. The image is decoration, without a text alternative.

**Contrast:** unchanged via box or veil, computed for the worst case – independent of the image. (A presentation without box and veil, checking the image, follows as a separate slice.)

**Storage:** The images belong to the theme but not in its JSON: in the theme library they sit next to `themes.json`, in each deck in the package next to `theme.json` – so a deck stays complete on any machine. When an image is added, the app scales it down to at most 2560 px width and stores it compressed. A changed image raises the theme's version; decks are offered the update.

## Consequences

HTML and PDF export embed the images like the slides' media. The preview in the theme editor shows the real image instead of the placeholder. Themes without an image behave as before.
