# 0037 – Fewer layouts

**Decision:** The gallery offers eight `Vorlage`s (layouts) in this order: Titelfolie (title slide), Agenda, Section, Titel + Inhalt (title + content), Zwei Spalten (two columns), Statement, Vollbild and – as the fallback, last – Leer (blank).

**What is dropped:** "Zwei Spalten 33:66" and "Zwei Spalten 66:33". "Zwei Spalten 50:50" is now simply called "Zwei Spalten" and produces `columns`.

**Why:** Less choice keeps decks consistent and the gallery manageable; the proportions were merely variants of the same layout.

**Existing decks:** Slides with `columns-1-2` or `columns-2-1` remain valid and are not migrated. The classes stay in the class system (ADR 0024); only the layouts for them are dropped. The `Folienart` (slide type) does not change (ADR 0016).
