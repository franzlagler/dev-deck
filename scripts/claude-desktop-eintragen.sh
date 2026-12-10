#!/bin/zsh
# Trägt Dev Deck als MCP-Server in Claude Desktop ein (siehe docs/agent-einrichten.md).
# Claude Desktop muss dafür beendet sein – sonst überschreibt es die Datei beim Beenden wieder.
set -e

PROJEKT="${0:A:h:h}"
HELFER="$PROJEKT/.build/xcode/Build/Products/Debug/DevDeck.app/Contents/MacOS/devdeck-mcp"
CONFIG="$HOME/Library/Application Support/Claude/claude_desktop_config.json"

if pgrep -x Claude >/dev/null; then
  echo "Claude Desktop läuft noch. Bitte mit ⌘Q beenden und das Skript erneut starten."
  exit 1
fi
if [[ ! -x "$HELFER" ]]; then
  echo "Hilfsprogramm fehlt: $HELFER – bitte zuerst die App bauen."
  exit 1
fi

mkdir -p "${CONFIG:h}"
[[ -f "$CONFIG" ]] && cp "$CONFIG" "$CONFIG.vor-dev-deck-$(date +%Y%m%d-%H%M%S)"

HELFER="$HELFER" CONFIG="$CONFIG" /usr/bin/python3 - <<'PY'
import json, os
pfad = os.environ["CONFIG"]
config = {}
if os.path.exists(pfad):
    inhalt = open(pfad).read()
    config = json.loads(inhalt) if inhalt.strip() else {}
config.setdefault("mcpServers", {})["dev-deck"] = {"command": os.environ["HELFER"]}
tmp = pfad + ".tmp"
with open(tmp, "w") as f:
    json.dump(config, f, indent=2, ensure_ascii=False)
    f.write("\n")
os.replace(tmp, pfad)
print("Eingetragen. MCP-Server jetzt:", ", ".join(sorted(config["mcpServers"])))
PY

echo "Fertig. Jetzt Claude Desktop wieder öffnen."
