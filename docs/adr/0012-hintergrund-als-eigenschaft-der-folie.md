---
status: accepted
---

# Background in the theme and on the slide, with free colors

Replaces the part "Hintergrundbilder" of ADR 0009 and extends the design option (Gestaltungsoption) "Hintergrund" there by free values.

**In the theme**, every layout (Vorlage) with a surface of its own sets its background – as in the slide master of Keynote – as **color**, **gradient** or (title slide and section) **image**:

- For color and gradient, every color is either a **theme color** – stored as a reference to the token (`var(--color-accent)`), so it follows along when the token changes – or a **custom color** (`#rrggbb`, fixed value). The earlier choices background color, surface and accent remain valid as a color with the corresponding token, including their previous contrast pairs.
- For other colors and gradients, the app chooses the text colors automatically and checks at every point (below); if no group suffices, that is a finding (Befund) of the theme (rule 4). Accent-colored texts that the theme explicitly chooses (e.g. kicker in accent color) must suffice on the background, otherwise rule 4 as well.
- **Image** means: this layout has a background image, which one is chosen by each slide itself – a theme has no media. As long as a slide has not chosen one, the app shows a placeholder image while editing; in presentation, PDF and HTML export the background color appears there. Box or veil then lie in the theme's background color.

**On the slide**, the background is an exception to the theme:

It is not in the HTML but a property of its own of the slide (`slides/<id>.hintergrund.json`), edited in the tab "Hintergrund" next to HTML and notes. There are four kinds:

- **Like the theme** (no background of its own) – default; the tab states what the theme sets for this layout.
- **Color** – a theme color (as a reference to the token) or a custom, opaque color; identical theme colors appear only once.
- **Gradient** – two colors, each a theme color or custom, linear (downward, to the right, diagonal) or circular.
- **Image** – a media item, edge to edge, either *Füllen* (fill, `object-fit: cover`) or *Einpassen* (fit, `contain`). As before only on title slide and section and always decorative; contrast is secured by the design option "Text auf Hintergrundbild" (box or veil, ADR 0009). The scaffold inserts the `<img class="background" alt="">` itself.

**Free colors despite "colors only via tokens":** Rule 10 remains unchanged for the HTML of a slide. The background, by contrast, is not arbitrary CSS but a value the app knows completely – that is why it may be free, provided the app checks contrast without gaps:

- The **text colors** are chosen by the app automatically: either those of the theme (text, muted text, heading, link) or throughout the text color on accent – whichever group has the better contrast on the background. Boxes, code blocks and other surfaces keep their checked theme colors.
- Checking is done against **every point** of the background; for a gradient at densely distributed samples over the whole surface (mixing in sRGB as in the browser), so also at the weakest point in the middle.
- If neither of the two groups reaches the minimum contrast (text 4.5 : 1, headings 3 : 1), that is a finding (rule 12). For the agent it is a hard block, as always.
- Accent-colored texts of the design (subtitle, kicker, agenda numbers) keep their accent color only if it suffices on the background; otherwise they take the muted text color.
- Title slide, section and statement become transparent on a background of their own and adopt the automatically chosen text colors.

Older decks with `<img class="background">` in the HTML are adopted on opening: the image becomes the property "image, fill", the tag disappears from the HTML. A hand-written `<img class="background">` is a finding (rule 12) that points to the tab.

Rejected: backgrounds only per slide (every section would have to get its gradient individually), colors and gradients only from theme tokens (too restricted, especially for gradients) and backgrounds as free CSS in the HTML (contrast no longer checkable).

## Consequences

Rule 12 is now called "Hintergrund" and checks image and contrast; the contrast needs the theme and is therefore checked at deck level. Scaffold, preview, presentation, PDF and HTML export set the background from the property. The agent reads it with `slide_lesen` and sets it with `hintergrund_setzen`. A theme change can invalidate a background (different text colors) – the check then shows a finding.
