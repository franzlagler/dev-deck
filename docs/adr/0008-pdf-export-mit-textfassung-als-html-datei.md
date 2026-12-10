---
status: accepted
---

# PDF export with the text version as a single HTML file

The visual export is now only a PDF; PNG is dropped. The PDF stays untagged and is explicitly marked as not accessible in the export dialog – the reasoning from ADR 0003 still holds: the print path via WebKit delivers no tags, and a PDF that looks accessible but is not would be worse than an openly visual export. Even Keynote produces tagged PDFs, but these fail accessibility checks.

The text version (Textfassung) is a single HTML file without styling (no CSS, no JavaScript, no media): real headings, lists, tables and language markup, images replaced by their text alternative, code entirely as text. As a single file it can be passed on together with the PDF, for example by mail – a folder as in the HTML export would easily get left behind. It is produced from the same structure as the HTML export, just without its styling and controls.

In the export dialog, "Barrierefreie Textfassung (HTML) beilegen" (include accessible text version) is checked by default and can be unchecked. The file could be deleted anyway; the preselected checkmark preserves the nudge to include it without patronizing the export.

Replaces ADR 0003. PDF/UA with its own tag pipeline (e.g. via the tagging API of Core Graphics) remains a goal for a later version.

## Consequences

Whoever removes the checkmark or passes on only the PDF passes on a non-accessible version. The presentable, accessible version with theme remains the HTML export.
