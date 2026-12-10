---
status: accepted (ergänzt ADR 0005 und ADR 0036)
---

# Settings: preferences only, agent with opt-in

**Guiding question:** The settings get what the person likes on this Mac. What belongs to the deck is with the deck. The accessibility rules and connections to the outside are never configurable (CLAUDE.md).

**Language** belongs to the deck and is chosen in the export dialog (`<html lang>`, document language of the PDF). The setting "Sprache neuer Decks" is dropped; a new deck gets the language the app runs in (ADR 0013).

**Tabs:** Allgemein (Decks: author name, theme of new decks; editor), Präsentieren (presenter view, remote control), Agent.

**Editor:** Font size, class suggestions in `class="…"` (on) and "HTML beim Verlassen der Folie einrücken" (indent HTML when leaving the slide; off). Indenting happens only when switching to another slide, never during automatic saving – otherwise the cursor would jump. ADR 0036 remains valid: indenting changes nothing else.

**Präsentieren:** additionally the time of day in the presenter view (on) and the font size of the notes (28 pt).

**Agent** (supplements ADR 0005):
- **Opt-in:** At the very top is "Agent verwenden", off by default. Off means: no connection, no program reaches Dev Deck, nothing of it in the tab except the explanation.
- **Fixed location of the helper program:** The app puts `devdeck-mcp` at `~/.devdeck/devdeck-mcp` and keeps it up to date. Claude Code and Claude Desktop start it from there, not from the app. That way the connection does not break when the app is moved or updated, and the instructions are correct on every Mac with its own user folder.
- **Setup:** For Claude Code the app shows the command with this Mac's path to copy. For Claude Desktop it enters the entry itself into `claude_desktop_config.json` after confirmation: the person chooses the file (or the folder), because the app lives in the sandbox. Other entries in the file stay; a file that cannot be read is never overwritten.
- **Permissions:** read only, edit, or also delete slides. Deleting is off by default. What the level does not allow, the tool rejects with the message `nicht_erlaubt`, which tells the agent to ask the person.
- **Check:** The tab shows the status and names what is missing (helper program, connection).
