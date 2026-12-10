---
status: accepted
---

# Folientitel as `<h2>`, page title as `<h1>` in the export

Changes the assumption of earlier ADRs and of `docs/plan-v1.md` that every slide has exactly one `<h1>`. Supplements ADR 0008 (`Textfassung`, text version) and ADR 0034.

**Slides start at `<h2>`.** The `Folientitel` (slide title) is the one `<h2>` of a slide; further headings below it start at `<h3>`. An `<h1>` in a slide is a `Befund` of the rule "Überschriftenebenen" (heading levels). This matches the page structure in the HTML export: a page has one `<h1>`, each slide is a section with an `<h2>`. Before, the export had an `<h1>` 20 times.

**The export wraps the `<h1>` around the slides.** The title of the page is entered in the Share window (field "Titel der Seite", page title), is stored in the deck (`seitentitel` in the manifest) and, when empty, is the title of the first slide. It is the `<h1>` above the slides and the `<title>` of the page. In reading mode it is visible, in presentation mode only for screen readers. In the app when presenting and in the PDF there is no page `<h1>`.

**`<section>` instead of `<article>`.** Each slide in the export is a `<section class="slide">`, not an `<article>`: a slide is a section of the page, not a self-contained piece of content.

**Older decks** are carried over on opening: if a slide has an `<h1>`, all its headings move one level deeper (`h1` → `h2`, `h2` → `h3` …, `h6` stays). A slide without an `<h1>` is already new and stays, so opening is repeatable. The slides' CSS, the layouts, slide types, examples, the text version and the prompt for the agent use `<h2>`. The text version keeps its own page structure (`<h1>` deck title, `<h2>` per slide).
