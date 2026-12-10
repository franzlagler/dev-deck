> **Zuerst:** In Dev Deck unter Einstellungen ▸ Agent „Claude darf das vorderste Deck lesen und bearbeiten“ einschalten. Ohne diese Erlaubnis läuft keine Verbindung. Dort stehen auch der Befehl für Claude Code und der Eintrag für Claude Desktop zum Kopieren.

# Agent einrichten (Claude Desktop und Claude Code)

Dev Deck bietet seine Werkzeuge über MCP an (ADR 0005). Der Chat läuft in Claude Desktop oder Claude Code mit deinem regulären Claude-Abo; Dev Deck muss dabei laufen und ein Deck geöffnet haben. Der Agent arbeitet immer am Deck im zuletzt aktiven Dev-Deck-Fenster.

Das Hilfsprogramm liegt im App-Bundle. Beim Entwickeln:

```
<Projektordner>/.build/xcode/Build/Products/Debug/DevDeck.app/Contents/MacOS/devdeck-mcp
```

Liegt die App später unter `/Applications`, entsprechend `/Applications/DevDeck.app/Contents/MacOS/devdeck-mcp`.

## Claude Code

Für alle Projekte verfügbar machen:

```bash
claude mcp add --scope user dev-deck -- "<Pfad zu devdeck-mcp>"
```

Prüfen mit `claude mcp list` bzw. `/mcp` in einer Sitzung.

## Claude Desktop

**Wichtig:** Claude Desktop muss dabei beendet sein (⌘Q). Läuft es, schreibt es beim Beenden seinen eigenen Stand der Datei zurück und der Eintrag ist wieder weg.

Am einfachsten: Claude Desktop beenden, dann im Terminal `scripts/claude-desktop-eintragen.sh` ausführen (legt eine Sicherung an und ergänzt nur den Eintrag), danach Claude Desktop öffnen.

Von Hand: In `~/Library/Application Support/Claude/claude_desktop_config.json` unter `mcpServers` eintragen (Datei anlegen, falls sie fehlt):

```json
{
  "mcpServers": {
    "dev-deck": {
      "command": "<Pfad zu devdeck-mcp>"
    }
  }
}
```

## Ausprobieren

Ein Deck in Dev Deck öffnen, eine Slide auswählen und in Claude schreiben, zum Beispiel: „Behebe in Dev Deck die Befunde auf der ausgewählten Slide.“ Claude ruft zuerst `kontext_lesen` auf und ändert dann die Slide – die Änderung erscheint sofort in der App.

## Wenn es nicht klappt

- **„Dev Deck läuft nicht oder ist nicht erreichbar“**: App starten; das Hilfsprogramm versucht das auch selbst.
- **„In Dev Deck ist kein Deck geöffnet“**: ein Deck öffnen oder anlegen.
- Die Verbindung steht in `~/.devdeck/verbindung.json` (Port und Geheimnis, wird bei jedem App-Start neu erzeugt).
