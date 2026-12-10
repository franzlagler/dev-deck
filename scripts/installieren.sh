#!/bin/zsh
# Builds Dev Deck from source and installs the app to ~/Applications.
# An app built on this Mac is not quarantined, so Gatekeeper does not block it.
# Requirements: macOS 26 on Apple Silicon, Xcode and XcodeGen (brew install xcodegen).
set -e

PROJEKT="${0:A:h:h}"
ZIEL="$HOME/Applications"
BUILD="$PROJEKT/.build/xcode"

if [[ "$(uname -m)" != "arm64" ]]; then
  echo "Dev Deck only runs on Apple Silicon (arm64)."
  exit 1
fi
if ! xcode-select -p >/dev/null 2>&1 || ! command -v xcodebuild >/dev/null; then
  echo "Xcode is missing. Please install Xcode and open it once."
  exit 1
fi
if ! command -v xcodegen >/dev/null; then
  echo "XcodeGen is missing. Install it with: brew install xcodegen"
  exit 1
fi
if pgrep -x DevDeck >/dev/null; then
  echo "Dev Deck is still running. Please quit it with ⌘Q and run the script again."
  exit 1
fi

cd "$PROJEKT"
echo "Generating project …"
xcodegen generate

echo "Release build …"
xcodebuild -scheme DevDeck -configuration Release -derivedDataPath "$BUILD" build | tail -3

APP="$BUILD/Build/Products/Release/DevDeck.app"
if [[ ! -d "$APP" ]]; then
  echo "Build not found: $APP"
  exit 1
fi

mkdir -p "$ZIEL"
rm -rf "$ZIEL/DevDeck.app"
ditto "$APP" "$ZIEL/DevDeck.app"
xattr -cr "$ZIEL/DevDeck.app"

echo "Done: $ZIEL/DevDeck.app"
open "$ZIEL/DevDeck.app"
