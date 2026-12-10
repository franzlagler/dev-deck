---
status: accepted
---

# Agent über MCP statt eingebautem Chat

Der Agent ist Claude in Claude Desktop oder Claude Code; Access Deck ruft selbst keine KI-API auf. Die App bietet ihre Agent-Werkzeuge (mit Regelwerk-Sperre und Schreibkonflikten aus ADR 0002) als lokalen MCP-Server an. Grund: Nutzer sollen ihr reguläres Claude-Abo verwenden können. Eine Drittanbieter-App darf sich nicht mit dem claude.ai-Login anmelden, und API-Nutzung wird nie über das Abo abgerechnet – der eingebaute Chat (Stand `2e85696`) hätte immer einen separat bezahlten API-Key gebraucht.

Beide Clients starten dasselbe Hilfsprogramm `accessdeck-mcp` aus dem App-Bundle und sprechen MCP über stdio. Das Hilfsprogramm reicht jeden Werkzeugaufruf an die laufende App weiter: Die App lauscht nur auf `127.0.0.1` an einem zufälligen Port und schreibt Port und ein zufälliges Geheimnis in `~/.accessdeck/verbindung.json` (Rechte 0600). Ohne das Geheimnis wird jede Verbindung sofort getrennt. Die App führt Aufrufe auf dem Deck im zuletzt aktiven Fenster aus. Dafür hat die sandboxed App eine Ausnahme-Berechtigung für genau diesen Ordner sowie die Server-Berechtigung.

## Considered Options

- **Eingebauter Chat mit API-Key** (ADR 0002 in der ersten Fassung): verworfen, weil er das Abo nicht nutzen kann.
- **Unix-Socket in `~/.accessdeck/`**: verworfen, weil die Sandbox das Binden eines Sockets außerhalb des App-Containers verbietet (`EPERM`), auch mit Ordner-Ausnahme. Im Container würde macOS den Zugriff des Clients auf die Daten einer anderen App blockieren oder nachfragen.
- **Apple Events**: verworfen, weil macOS die Automatisierungs-Erlaubnis dem startenden Client (z. B. Claude Desktop) zuordnet und sie ohne passende Angabe im Client still verweigern kann.
- **Lokaler TCP-Port ohne Geheimnis**: verworfen, weil jeder Prozess jedes Benutzers ihn ansprechen könnte.

## Consequences

Der Chat liegt nicht im Access-Deck-Fenster, sondern in Claude Desktop oder Claude Code (z. B. im Split View daneben). Ohne laufende App gibt es keinen Agent; das Hilfsprogramm versucht dann, sie zu starten. Programme desselben Benutzers können die Verbindungsdatei lesen und die Werkzeuge ebenfalls nutzen – dieselbe Vertrauensgrenze, innerhalb der Claude Code ohnehin Dateizugriff hat. Ersetzt den Abschnitt zur Anbindung in ADR 0002; dessen Regeln für Schreibzugriffe gelten weiter.
