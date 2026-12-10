---
status: accepted (ergänzt ADR 0005 und ADR 0036)
---

# Einstellungen: nur Vorlieben, Agent mit Opt-in

**Leitfrage:** In die Einstellungen kommt, was die Person an diesem Mac mag. Was zum Deck gehört, steht beim Deck. Die Regeln der Barrierefreiheit und Verbindungen nach außen sind nie einstellbar (CLAUDE.md).

**Sprache** gehört zum Deck und wird im Export-Dialog gewählt (`<html lang>`, Dokumentsprache des PDFs). Die Einstellung „Sprache neuer Decks“ entfällt; ein neues Deck bekommt die Sprache, in der die App läuft (ADR 0013).

**Reiter:** Allgemein (Decks: Autorenname, Theme neuer Decks; Editor), Präsentieren (Presenter-Ansicht, Fernbedienung), Agent.

**Editor:** Schriftgröße, Klassenvorschläge in `class="…"` (an) und „HTML beim Verlassen der Folie einrücken“ (aus). Das Einrücken geschieht nur beim Wechsel zu einer anderen Folie, nie beim automatischen Sichern – sonst spränge der Cursor. ADR 0036 bleibt gültig: Das Einrücken ändert sonst nichts.

**Präsentieren:** zusätzlich die Uhrzeit in der Presenter-Ansicht (an) und die Schriftgröße der Notizen (28 pt).

**Agent** (ergänzt ADR 0005):
- **Opt-in:** Ganz oben steht „Agent verwenden“, standardmäßig aus. Aus heißt: keine Verbindung, kein Programm kommt an Dev Deck heran, nichts davon im Reiter außer der Erklärung.
- **Fester Ort des Hilfsprogramms:** Die App legt `devdeck-mcp` nach `~/.devdeck/devdeck-mcp` und hält es aktuell. Claude Code und Claude Desktop starten es von dort, nicht aus der App. So bricht die Verbindung nicht, wenn die App verschoben oder aktualisiert wird, und die Anleitung stimmt auf jedem Mac mit dem eigenen Benutzerordner.
- **Einrichten:** Für Claude Code zeigt die App den Befehl mit dem Pfad dieses Macs zum Kopieren. Für Claude Desktop trägt sie den Eintrag nach Bestätigung selbst in `claude_desktop_config.json` ein: Die Person wählt die Datei (oder den Ordner), weil die App in der Sandbox liegt. Andere Einträge der Datei bleiben, eine Datei, die sich nicht lesen lässt, wird nie überschrieben.
- **Rechte:** nur lesen, bearbeiten oder auch Folien löschen. Löschen ist standardmäßig aus. Was die Stufe nicht erlaubt, lehnt das Werkzeug mit der Meldung `nicht_erlaubt` ab, die dem Agenten sagt, dass er die Person fragen soll.
- **Prüfen:** Der Reiter zeigt Status und nennt, was fehlt (Hilfsprogramm, Anbindung).
