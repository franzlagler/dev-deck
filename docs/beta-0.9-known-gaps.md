# Private Beta 0.9.0 – Status and Known Gaps

For my own Mac only. No App Store, no distribution.

## Status

- Version 0.9.0 (build 1), release build, ad-hoc signed, installed in `~/Applications/DevDeck.app`.
- Bundle ID `com.example.devdeck`; data in the sandbox container `~/Library/Containers/com.example.devdeck` and in `~/.devdeck/`.
- Backup before the beta: `~/Documents/DevDeck-Sicherung/` (container and `~/.devdeck`).

## Memory (measured, rough)

| State | Footprint |
|---|---|
| Idle, no deck | 95 MB |
| Deck with 13 slides | 335 MB, plus about 195 MB in the WebKit processes |
| Second deck with 50 slides added | 447 MB (without WebKit processes) |

Most of the memory goes to each window (preview, editor); each slide costs one to two MB. Not measured: presenting and exporting large decks, decks with more than 50 slides.

## Known Gaps

**Distribution**
- Not notarized, only ad-hoc signed: on another Mac, Gatekeeper blocks the app.
- No automatic updates.
- The sandbox has temporary exceptions (reading `.claude.json` and the Claude Desktop configuration). This is not App Store compatible.

**Usage**
- Theme picker at launch and on ⌘N (ADR 0068): ⌘N opens the picker (confirmed by the user). Accessing the document controller while the menus are being built crashes the app (see the ADR).
- Export only in German and English (ADR 0066).

**Agent**
- The agent may not delete slides unless this is allowed in Settings under Agent (intentional, not a bug).
- Agent access is off by default.

**Themes**
- Built-in themes start at version 1 (ADR 0067); there is no revision management.

**Not verified**
- Using the app itself with VoiceOver and keyboard across all windows (only parts checked).
- Remote control over the network with more than one device.

## Before every new beta build

1. Increase `CURRENT_PROJECT_VERSION` in `project.yml`.
2. `swift test`, release build, copy to `~/Applications`.
3. Renew the backup of the container and `~/.devdeck`.
