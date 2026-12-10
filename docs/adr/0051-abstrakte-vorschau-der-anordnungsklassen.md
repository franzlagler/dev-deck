# 0051 – Abstract preview of all classes

**Decision:** For **every class**, the class reference shows a schematic instead of a slide in the theme: arrangement (`columns`, `push-…`), surfaces (`box`, `callout-…`), Bausteine (building blocks: `flow-…`, `group-…`, `hierarchy`, `cycle`, `pyramid`, `matrix`, `comparison`, `chart-…`), text (`muted`, `visually-hidden`) and the Größenstufen (size steps: `size-…`). A schematic consists of areas in proportions of the slide: gray for title and text to give orientation, in the accent color the element that the class moves or divides, as a box, note or chart part, what it effects; dashed a target area or a highlight.

**Why:** A schematic shows the structure identically in every theme, is quick to read and needs no rendering. For arrangement, what matters is where something sits; for Bausteine and sizes, the form and the order, not the deck's colors. How it looks in your own theme is shown by the theme editor and the slide preview.

**Light and dark:** The schematic uses system colors and switches with the light or dark appearance of the app. Without a caption below it; VoiceOver reads "Schema von …" (schematic of …).

**Technique:** `Klassen.schema(fuer:)` delivers the areas (rectangle, circle, ring segment, line, arrow) as data in the domain logic; the app draws them. A test ensures that every class in the catalog has a schematic and that all areas lie within the slide.
