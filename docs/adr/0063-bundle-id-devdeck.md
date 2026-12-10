# 0063 – Bundle ID `com.example.devdeck`, no more `.accessdeck` files

Status: accepted. Replaces the parts of ADR 0017 that wanted to keep "Access Deck".

**Decision:** The name "Access Deck" no longer appears anywhere. The bundle ID is `com.example.devdeck`, the app reads and writes only `.devdeck` decks (type `com.example.devdeck.deck`), and taking over the old `AccessDeck` folder from Application Support is dropped.

**Why:** The app is not yet in wide use, and the bundle ID should be final before a beta. Any later change would move the sandbox container (themes, settings) and the file association.

**Consequences:** The app gets a new sandbox container. Data from the container `com.example.accessdeck` (theme library, settings) has to be carried over by hand once. Old `.accessdeck` decks can no longer be opened; whoever has one renames the extension to `.devdeck`.
