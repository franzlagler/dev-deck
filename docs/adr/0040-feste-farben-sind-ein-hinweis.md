# 0040 – Verstoß only for what is measurable, otherwise Hinweis

**Decision:** A `Befund` (finding) is a **Verstoß** (violation) only if the app can unambiguously measure or establish the error and it affects people using a screen reader or with a visual impairment. Everything else is a **Hinweis** (note; ADR 0039). A Hinweis does not block the agent and does not warn before presenting and export (ADR 0031). A block that can be circumvented by hand otherwise protects only against the agent, not against the error.

**Verstoß:** Folientitel (no or empty title), Textalternativen (text alternatives), Sprache (language), Tabellenköpfe (table headers), empty headings (`<h3>` to `<h6>`), contrast in the theme, solid background without sufficient contrast, invalid background color, `<marquee>` and `<blink>`.

**Hinweis:** several `<h2>` in a slide, Überschriftenebenen (heading levels; skipped level, `<h1>` in the slide; reviewers may count this as a violation of 1.3.1, but WCAG does not list it as a failure), Absätze und Listen (paragraphs and lists), empty paragraphs, Lesereihenfolge (reading order), Gute Alternativtexte (good alternative texts), Videos, Linktexte (link texts), Text auf Bild (text on image), background with gradient or image in the HTML, fixed colors, Bewegung (motion), Bausteine and Folienart.

**Newly separated:** "Leere Elemente" (empty elements) splits into "Leere Überschriften" (empty headings; Verstoß, identifier `leere-ueberschriften`) and "Leere Absätze" (empty paragraphs; Hinweis, identifier `leere-elemente`).

**Fixed colors:** A fixed color (#…, rgb(), color name, color-mix) in the `style` attribute, in a `<style>` block or in inline SVG is a Hinweis, never a Verstoß. This replaces the strictness from ADR 0019. Colors preferably come from the theme, because only there does the app secure the contrast. The agent avoids fixed colors and tells the user at the end where it used one.

**Motion:** `animation`, `transition` or `@keyframes` in a slide always produce a Hinweis, even if `prefers-reduced-motion` is present, because in a talk the presenter's setting applies, not the audience's. The Hinweis names the rules: nothing running by itself for longer than 5 seconds, nothing flashing more than three times per second, nothing conveyed only through motion. The HTML export turns motion off automatically under the system's "Reduce motion" (`@media (prefers-reduced-motion: reduce)` in `stil.css`). The rule does not appear on the rules page (ADR 0038) until there is a concept for slide animation.
