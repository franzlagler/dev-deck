# 0068 – A new presentation starts with the theme selection

Status: accepted.

## Decision

When Dev Deck starts without an open deck, the app shows the window "Neue Präsentation" instead of the Open dialog: all themes of the library as cards with the same preview as in the theme library. One click creates a new deck with that theme. "Öffnen …" and "Abbrechen" are in the window. File ▸ Neu … (⌘N) opens the same window. "Öffnen …" (⌘O) and "Benutzte Präsentationen" are separate menu items next to it.

The theme from the settings ("Neue Decks") now applies only when a new deck is created without a selection.

## Why

The theme shapes a deck from the first slide on. Anyone who chooses it only later in the deck first sees a deck they did not want. The Open dialog at startup, by contrast, shows only files.

## Implementation and limits

- `DocumentGroupLaunchScene` does not exist on macOS, so there is a separate `Window` as the first scene and `applicationShouldOpenUntitledFile` returns "false".
- A subclass of `NSDocumentController` crashes at startup because SwiftUI creates its own controller. So does accessing `NSDocumentController.shared` while the menus are being built. Menu items therefore access it only after startup.
- The chosen theme passes the selection to `DeckDocument.neuesDeck()` via a small variable (`GewaehltesTheme`) and is consumed once.
