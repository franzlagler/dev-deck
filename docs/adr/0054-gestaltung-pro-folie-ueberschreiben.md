---
status: accepted (ersetzt Teile von ADR 0047)
---

# Overriding the design per slide, tab "Format"

Replaces the sentence from ADR 0047 that, for framed slides, the theme alone determines the layout.

**Decision:** A framed slide (Titelfolie, Agenda, Section, Statement) can override the Gestaltungsoptionen (design options) of its Folientyp (slide type) individually: Ausrichtung (alignment), Vertikale Lage (vertical position), Größe (size), color of Untertitel (subtitle) and Dachzeile (kicker), for the Agenda arrangement and list markers. The background was already overridable (ADR 0012, 0015, 0053).

- **Storage:** The slide has a slim list `gestaltung` (key of the option → value), in the package's manifest only for slides that deviate. What is not set counts as "Wie im Theme" (as in the theme). An invalid key or value, an option of another Folientyp or a fixed value (ADR 0047) is ignored.
- **Effect:** The slide's theme is the deck's theme with the overrides. While editing, it applies to the whole preview. In the HTML export the slide gets `data-format="n"`, and only the rules that differ from those of the theme are added in the stylesheet – limited to this slide, as already with the background (`data-background`).
- **Free slides** have no layout options in the theme (ADR 0047) and thus no overrides either.
- **Interface:** The tab "Hintergrund" in the inspector is called "Format", like the Format menu, and contains the same groups and rows as the theme editor. A deviation from the theme is visibly marked and can be reset per row and for all. The Agenda option "Format" of the number is called "Zählweise" (counting style).
- **Contrast:** It is checked for the slide with its overrides, with the same rules and findings as for the theme.
- **Agent:** A tool sets and removes overrides of a slide.

**Why:** A deck needs individual exceptions – a Titelfolie at the left instead of centered, a horizontal Agenda – without creating a second theme for it. The overrides are slim and apply only where they are set; the theme stays the basis.
