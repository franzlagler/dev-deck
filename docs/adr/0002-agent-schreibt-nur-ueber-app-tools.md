---
status: accepted – Anbindung über die Messages API ersetzt durch ADR 0005
---

# Agent schreibt nur über Tools der App

Die App spricht die Anthropic Messages API direkt an (API-Key des Nutzers im Keychain) und lässt den Agent das Deck ausschließlich über eigene Tools verändern. Jeder Schreibzugriff wird gegen das Regelwerk und auf Verweisfehler geprüft; erzeugt er einen Befund, wird er abgelehnt und der Agent korrigiert selbst. Nur so ist garantiert, dass Agent-Änderungen barrierefrei sind.

Das Deck bleibt während eines Agent-Auftrags für den Nutzer bearbeitbar, und Agent-Änderungen haben kein eigenes Undo. Damit gleichzeitige Änderungen des Nutzers nie still verloren gehen, folgen die Schreibtools dem Muster von Claude Code: Der Agent darf eine Slide nur schreiben, wenn er ihren aktuellen Stand gelesen hat, und ändert bevorzugt per Ersetzen einer exakten Textstelle. Passt der Stand oder die Textstelle nicht mehr, ist das ein Schreibkonflikt: Der Schreibversuch wird abgelehnt, und der Agent liest neu.

## Considered Options

- **Claude Code / Agent SDK als externer Prozess**: Würde die Dateien im Package direkt schreiben und damit die Prüfung umgehen; bräuchte außerdem eine Node- oder Python-Laufzeit neben der nativen App.
- **MCP-Server in der App für externe Claude-Clients**: Für später denkbar, da er dieselben Tools samt Prüfung nach außen anbieten kann – aber nicht als einzige Anbindung, weil der Chat in der App leben soll.
- **Deck während eines Agent-Auftrags sperren** und den Auftrag als einen Undo-Schritt bündeln: verworfen, weil der Nutzer ohne Wartezeit parallel weiterarbeiten will.
- **Letzter Schreibender gewinnt**: verworfen, weil Nutzeränderungen ohne Undo still verloren gingen.

## Consequences

Nutzer brauchen einen eigenen Anthropic-API-Key; ein Claude-Abo allein genügt nicht. Agent-Änderungen lassen sich nur durch eine weitere Änderung zurücknehmen – manuell oder per Auftrag an den Agent.
