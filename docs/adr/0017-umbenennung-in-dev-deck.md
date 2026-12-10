---
status: accepted (teilweise ersetzt durch ADR 0063: Bundle-ID und .accessdeck-Dateien)
---

# Umbenennung in Dev Deck

Die App heißt **Dev Deck**, Untertitel **„HTML slides. Accessibility first.“** (in beiden Sprachen englisch, als Markenzeile).

**Warum:** „Access“ wird selten als Barrierefreiheit gelesen (eher Zugriff, Fernzugriff, Microsoft Access), und „Deck“ mit einem Thema davor klingt nach Lernkarten (A11y Deck, Access Deck). „Deck“ mit der Zielgruppe davor liest sich als Werkzeug für Developer; „Deck“ steht im Englischen für eine Präsentation (slide deck, pitch deck). Die Barrierefreiheit trägt der Untertitel – ehrlich als Haltung („first“), nicht als Garantie: Manuelle Änderungen mit Befund bleiben möglich (ADR 0004).

**Was sich ändert:**
- Anzeigename, Produkt, Swift-Package (`DevDeckCore`), Xcode-Schema `DevDeck`.
- Dateiendung `.devdeck` (Typ `com.example.devdeck.deck`). `.accessdeck`-Dateien öffnen und speichern weiterhin; neue Decks entstehen als `.devdeck`.
- MCP (ADR 0005): Hilfsprogramm `devdeck-mcp`, Servername `dev-deck`, Verbindungsordner `~/.devdeck`. Bestehende Einträge in Claude Desktop oder Claude Code müssen einmal neu eingetragen werden; `~/.accessdeck` kann gelöscht werden.
- Theme-Bibliothek: Ordner `DevDeck` in Application Support; der alte Ordner `AccessDeck` wird beim ersten Start übernommen.

**Was bleibt:** Die Bundle-ID `com.example.accessdeck`. Die App läuft in der Sandbox; eine neue Bundle-ID bekäme einen neuen, leeren Container, Theme-Bibliothek und Einstellungen wären weg, und die App dürfte den alten Container nicht lesen. Die Bundle-ID sieht niemand; sie wechselt erst mit einer echten Kennung statt `com.example`.

Frühere ADRs sprechen von „Access Deck“; gemeint ist dieselbe App.
