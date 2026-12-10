---
status: accepted
---

# Folientitel als `<h2>`, Seitentitel als `<h1>` im Export

Ändert die Annahme früherer ADRs und von `docs/plan-v1.md`, jede Folie habe genau eine `<h1>`. Ergänzt ADR 0008 (Textfassung) und ADR 0034.

**Folien beginnen bei `<h2>`.** Der Folientitel ist die eine `<h2>` einer Folie; weitere Überschriften darunter beginnen bei `<h3>`. Eine `<h1>` in einer Folie ist ein Befund der Regel „Überschriftenebenen“. Das passt zur Seitenstruktur im HTML-Export: Eine Seite hat eine `<h1>`, jede Folie ist ein Abschnitt mit einer `<h2>`. Vorher stand im Export 20-mal eine `<h1>`.

**Der Export legt die `<h1>` um die Folien.** Der Titel der Seite wird im Teilen-Fenster eingegeben (Feld „Titel der Seite“), steht im Deck (`seitentitel` im Manifest) und ist leer der Titel der ersten Folie. Er ist die `<h1>` über den Folien und der `<title>` der Seite. Im Lesemodus ist sie sichtbar, im Vortragsmodus nur für Screenreader. In der App beim Präsentieren und im PDF gibt es keine Seiten-`<h1>`.

**`<section>` statt `<article>`.** Jede Folie im Export ist ein `<section class="slide">`, kein `<article>`: Eine Folie ist ein Abschnitt der Seite, kein eigenständiger Beitrag.

**Ältere Decks** werden beim Öffnen übernommen: Hat eine Folie eine `<h1>`, rücken alle ihre Überschriften eine Ebene tiefer (`h1` → `h2`, `h2` → `h3` …, `h6` bleibt). Eine Folie ohne `<h1>` ist schon neu und bleibt, das Öffnen ist also wiederholbar. Das CSS der Folien, die Vorlagen, Folienarten, Beispiele, die Textfassung und der Prompt für den Agent verwenden `<h2>`. Die Textfassung behält ihre eigene Seitenstruktur (`<h1>` Decktitel, `<h2>` je Folie).
