# 0052 – Help menu and help window

**Decision:** After the macOS search field, the Help menu has four entries, in three groups:

```
Dev Deck Hilfe                ⇧⌘/
──────────────────────────────
Klassen nachschlagen          ⌥⌘R
Regeln nachschlagen
──────────────────────────────
Agent einrichten …
```

- **Dev Deck Hilfe** opens a window with three chapters – Erste Schritte (first steps), Folienarten (slide types), Kurzbefehle (shortcuts) – built like the class and rules pages (chapters on the left, content on the right). It replaces the macOS default entry, which leads nowhere without a help book.
- **Klassen nachschlagen** and **Regeln nachschlagen** open the two existing reference works (class reference, ADR 0051; rules, ADR 0032). The menu item names the action, the window title the content.
- **Agent einrichten …** opens the settings at the "Agent" tab, where permission, command for Claude Code and entry for Claude Desktop are (ADR 0005). The instructions are not written a second time in the help.

**Why not "Über Klassen" or "Referenz":** "Über" (about) is reserved on the Mac for the app's info window. Verbs ("nachschlagen", "einrichten") say what happens.

**Content as data:** Chapters and shortcuts are data in the domain logic (`Hilfe`) and are tested, including their English version. The shortcuts appear there a second time alongside the app's menus; if one changes, it must also be changed in `Hilfe.kurzbefehle`.
