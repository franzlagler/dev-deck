# 0037 – Fewer layouts

**Decision:** The gallery offers eight layouts in this order: title slide, Agenda, Section, Title + Content, Two Columns, Statement, Full screen and – as the fallback, last – Blank.

**What is dropped:** "Two Columns 33:66" and "Two Columns 66:33". "Two Columns 50:50" is now simply called "Two Columns" and produces `columns`.

**Why:** Less choice keeps decks consistent and the gallery manageable; the proportions were merely variants of the same layout.

**Existing decks:** Slides with `columns-1-2` or `columns-2-1` remain valid and are not migrated. The classes stay in the class system (ADR 0024); only the layouts for them are dropped. The slide type does not change (ADR 0016).
