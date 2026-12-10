#!/bin/zsh
# Baut Dev Deck aus dem Quelltext und installiert die App nach ~/Applications.
# Eine auf diesem Mac gebaute App steht nicht unter Quarantäne, Gatekeeper blockiert sie also nicht.
# Voraussetzungen: macOS 26 auf Apple Silicon, Xcode und XcodeGen (brew install xcodegen).
set -e

PROJEKT="${0:A:h:h}"
ZIEL="$HOME/Applications"
BUILD="$PROJEKT/.build/xcode"

if [[ "$(uname -m)" != "arm64" ]]; then
  echo "Dev Deck läuft nur auf Apple Silicon (arm64)."
  exit 1
fi
if ! xcode-select -p >/dev/null 2>&1 || ! command -v xcodebuild >/dev/null; then
  echo "Xcode fehlt. Bitte Xcode installieren und einmal öffnen."
  exit 1
fi
if ! command -v xcodegen >/dev/null; then
  echo "XcodeGen fehlt. Installieren mit: brew install xcodegen"
  exit 1
fi
if pgrep -x DevDeck >/dev/null; then
  echo "Dev Deck läuft noch. Bitte mit ⌘Q beenden und das Skript erneut starten."
  exit 1
fi

cd "$PROJEKT"
echo "Projekt erzeugen …"
xcodegen generate

echo "Release-Build …"
xcodebuild -scheme DevDeck -configuration Release -derivedDataPath "$BUILD" build | tail -3

APP="$BUILD/Build/Products/Release/DevDeck.app"
if [[ ! -d "$APP" ]]; then
  echo "Build nicht gefunden: $APP"
  exit 1
fi

mkdir -p "$ZIEL"
rm -rf "$ZIEL/DevDeck.app"
ditto "$APP" "$ZIEL/DevDeck.app"
xattr -cr "$ZIEL/DevDeck.app"

echo "Fertig: $ZIEL/DevDeck.app"
open "$ZIEL/DevDeck.app"
