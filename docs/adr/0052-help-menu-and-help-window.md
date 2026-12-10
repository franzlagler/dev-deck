# 0052 – Help menu and help window

**Decision:** After the macOS search field, the Help menu has four entries, in three groups:

```
Dev Deck Help                ⇧⌘/
──────────────────────────────
Look Up Classes              ⌥⌘R
Look Up Rules
──────────────────────────────
Set Up Agent …
```

- **Dev Deck Help** opens a window with three chapters – Getting started, slide types, keyboard shortcuts – built like the class and rules pages (chapters on the left, content on the right). It replaces the macOS default entry, which leads nowhere without a help book.
- **Look Up Classes** and **Look Up Rules** open the two existing reference works (class reference, ADR 0051; rules, ADR 0032). The menu item names the action, the window title the content.
- **Set Up Agent …** opens the settings at the "Agent" tab, where permission, command for Claude Code and entry for Claude Desktop are (ADR 0005). The instructions are not written a second time in the help.

**Why not "About Classes" or "Reference":** "About" is reserved on the Mac for the app's info window. Verbs ("Look Up", "Set Up") say what happens.

**Content as data:** Chapters and shortcuts are data in the domain logic (`Help`) and are tested, including their English version. The shortcuts appear there a second time alongside the app's menus; if one changes, it must also be changed in `Help.shortcuts`.
