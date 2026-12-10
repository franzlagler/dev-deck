# 0040 – Violation only for what is measurable, otherwise Notice

**Decision:** A Finding is a **violation** only if the app can unambiguously measure or establish the error and it affects people using a screen reader or with a visual impairment. Everything else is a **notice** (ADR 0039). A notice does not block the agent and does not warn before presenting and export (ADR 0031). A block that can be circumvented by hand otherwise protects only against the agent, not against the error.

**Violation:** slide title (no or empty title), text alternatives, Language, Table headers, empty headings (`<h3>` to `<h6>`), contrast in the theme, solid background without sufficient contrast, invalid background color, `<marquee>` and `<blink>`.

**Notice:** several `<h2>` in a slide, Heading levels (skipped level, `<h1>` in the slide; reviewers may count this as a violation of 1.3.1, but WCAG does not list it as a failure), Paragraphs and lists, empty paragraphs, Reading order, Good alternative texts, Videos, Link texts, Text on image, background with gradient or image in the HTML, fixed colors, Motion, building blocks and slide type.

**Newly separated:** "Empty elements" splits into "Empty headings" (violation, identifier `empty-headings`) and "Empty paragraphs" (notice, identifier `empty-elements`).

**Fixed colors:** A fixed color (#…, rgb(), color name, color-mix) in the `style` attribute, in a `<style>` block or in inline SVG is a notice, never a violation. This replaces the strictness from ADR 0019. Colors preferably come from the theme, because only there does the app secure the contrast. The agent avoids fixed colors and tells the user at the end where it used one.

**Motion:** `animation`, `transition` or `@keyframes` in a slide always produce a notice, even if `prefers-reduced-motion` is present, because in a talk the presenter's setting applies, not the audience's. The notice names the rules: nothing running by itself for longer than 5 seconds, nothing flashing more than three times per second, nothing conveyed only through motion. The HTML export turns motion off automatically under the system's "Reduce motion" (`@media (prefers-reduced-motion: reduce)` in `style.css`). The rule does not appear on the rules page (ADR 0038) until there is a concept for slide animation.
