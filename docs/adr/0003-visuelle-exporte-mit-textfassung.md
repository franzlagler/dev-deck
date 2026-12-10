---
status: superseded by ADR 0008
---

# Visual exports with a text version instead of PDF/UA

PDF and PNG are offered as visual exports, explicitly marked as not accessible in the export dialog and always delivered together with a text version (Textfassung); the accessible version of the deck is the HTML export. A tagged PDF/UA would need its own pipeline, because the standard print path on macOS produces untagged PDFs – a PDF that looks accessible but is not would be worse than an openly visual export. PDF/UA remains a goal for a later version.

## Consequences

Whoever passes on only the PDF passes on a non-accessible version; the text version has to be included deliberately.
