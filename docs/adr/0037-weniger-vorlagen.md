# 0037 – Weniger Vorlagen

**Entscheidung:** Die Galerie bietet acht Vorlagen in dieser Reihenfolge: Titelfolie, Agenda, Section, Titel + Inhalt, Zwei Spalten, Statement, Vollbild und – als Rückfallebene zuletzt – Leer.

**Was entfällt:** „Zwei Spalten 33:66“ und „Zwei Spalten 66:33“. „Zwei Spalten 50:50“ heißt nur noch „Zwei Spalten“ und erzeugt `columns`.

**Warum:** Weniger Auswahl hält Decks einheitlich und die Galerie überschaubar; die Proportionen waren nur Varianten desselben Layouts.

**Bestehende Decks:** Folien mit `columns-1-2` oder `columns-2-1` bleiben gültig und werden nicht migriert. Die Klassen bleiben im Klassensystem (ADR 0024), nur die Vorlagen dafür entfallen. Die Folienart ändert sich nicht (ADR 0016).
