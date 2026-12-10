> **First:** In Dev Deck, under Einstellungen ▸ Agent, turn on „Claude darf das vorderste Deck lesen und bearbeiten“ (allow Claude to read and edit the frontmost deck). Without this permission no connection runs. The command for Claude Code and the entry for Claude Desktop are also there to copy.

# Setting up the agent (Claude Desktop and Claude Code)

Dev Deck offers its tools over MCP (ADR 0005). The chat runs in Claude Desktop or Claude Code with your regular Claude subscription; Dev Deck must be running with a deck open. The agent always works on the deck in the most recently active Dev Deck window.

The helper program is located in the app bundle. During development:

```
<Projektordner>/.build/xcode/Build/Products/Debug/DevDeck.app/Contents/MacOS/devdeck-mcp
```

If the app is later located in `/Applications`, use `/Applications/DevDeck.app/Contents/MacOS/devdeck-mcp` accordingly.

## Claude Code

Make it available for all projects:

```bash
claude mcp add --scope user dev-deck -- "<Pfad zu devdeck-mcp>"
```

Check with `claude mcp list` or `/mcp` in a session.

## Claude Desktop

**Important:** Claude Desktop must be quit (⌘Q) for this. If it is running, it writes its own version of the file back when it quits, and the entry is gone again.

Easiest way: quit Claude Desktop, then run `scripts/claude-desktop-eintragen.sh` in the Terminal (it creates a backup and only adds the entry), then open Claude Desktop.

By hand: in `~/Library/Application Support/Claude/claude_desktop_config.json`, add the entry under `mcpServers` (create the file if it is missing):

```json
{
  "mcpServers": {
    "dev-deck": {
      "command": "<Pfad zu devdeck-mcp>"
    }
  }
}
```

## Trying it out

Open a deck in Dev Deck, select a Slide and write in Claude, for example: „Behebe in Dev Deck die Befunde auf der ausgewählten Slide.“ (Fix the findings on the selected slide in Dev Deck.) Claude first calls `kontext_lesen` and then changes the Slide – the change appears in the app immediately.

## If it does not work

- **„Dev Deck läuft nicht oder ist nicht erreichbar“** (Dev Deck is not running or not reachable): start the app; the helper program also tries to do this itself.
- **„In Dev Deck ist kein Deck geöffnet“** (No deck is open in Dev Deck): open or create a deck.
- The connection is stored in `~/.devdeck/verbindung.json` (port and secret, regenerated on every app start).
