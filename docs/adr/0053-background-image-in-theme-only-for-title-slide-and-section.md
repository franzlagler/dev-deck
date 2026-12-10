---
status: accepted (supersedes parts of ADR 0015)
---

# Background image in the theme only for title slide and Section

Replaces the part of ADR 0015 that gives Statement and Agenda a background image in the theme.

**Decision:** Color and gradient exist as a background for every framed slide type – title slide, Section, Statement and Agenda. An image exists in the theme only for **title slide** and **Section**.

- **Statement** keeps color and gradient, loses the image. The options "Soften image" and "Text color on image" are fixed there (no longer in the theme editor).
- **Agenda**, like Statement, gets the option "Background" with color and gradient (`agenda-background`). The option "`agenda-background-image`" is dropped. The font colors of the Agenda – title, subtitle, list markers – follow the background as with the other slide types; the contrast pairs and the check of gradients apply to it too.
- **Older themes** with `image` for Statement or Agenda keep loading. The choice counts as color, no placeholder image appears, the values stay in the theme package.
- **The individual slide** is not affected: every slide can still have its own background image (ADR 0015 remains valid for that), with veil and the note "Check yourself" (check it yourself).

**Why:** An Agenda and a Statement carry text and stand on their own; in the theme an image belongs to the slides that open a topic. Color and gradient secure the contrast at every point (ADR 0012), the image only with a veil and a check note.
