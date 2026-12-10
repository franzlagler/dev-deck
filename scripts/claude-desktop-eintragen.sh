#!/bin/zsh
# Registers Dev Deck as an MCP server in Claude Desktop (see docs/agent-einrichten.md).
# Claude Desktop must be quit for this, otherwise it overwrites the file again when it quits.
set -e

PROJEKT="${0:A:h:h}"
HELFER="$PROJEKT/.build/xcode/Build/Products/Debug/DevDeck.app/Contents/MacOS/devdeck-mcp"
CONFIG="$HOME/Library/Application Support/Claude/claude_desktop_config.json"

if pgrep -x Claude >/dev/null; then
  echo "Claude Desktop is still running. Please quit it with ⌘Q and run the script again."
  exit 1
fi
if [[ ! -x "$HELFER" ]]; then
  echo "Helper program missing: $HELFER – please build the app first."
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
print("Registered. MCP servers now:", ", ".join(sorted(config["mcpServers"])))
PY

echo "Done. Now reopen Claude Desktop."
