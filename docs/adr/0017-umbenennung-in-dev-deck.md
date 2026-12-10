---
status: accepted (partly superseded by ADR 0063: bundle ID and .accessdeck files)
---

# Renaming to Dev Deck

The app is called **Dev Deck**, subtitle **"HTML slides. Accessibility first."** (in English in both languages, as a tagline).

**Why:** "Access" is rarely read as accessibility (rather access, remote access, Microsoft Access), and "Deck" with a topic in front sounds like flashcards (A11y Deck, Access Deck). "Deck" with the target group in front reads as a tool for developers; "deck" in English stands for a presentation (slide deck, pitch deck). Accessibility is carried by the subtitle – honestly as an attitude ("first"), not as a guarantee: manual changes with a finding (Befund) remain possible (ADR 0004).

**What changes:**
- Display name, product, Swift package (`DevDeckCore`), Xcode scheme `DevDeck`.
- File extension `.devdeck` (type `com.example.devdeck.deck`). `.accessdeck` files still open and save; new decks are created as `.devdeck`.
- MCP (ADR 0005): helper program `devdeck-mcp`, server name `dev-deck`, connection folder `~/.devdeck`. Existing entries in Claude Desktop or Claude Code must be re-entered once; `~/.accessdeck` can be deleted.
- Theme library: folder `DevDeck` in Application Support; the old folder `AccessDeck` is adopted on first start.

**What stays:** The bundle ID `com.example.accessdeck`. The app runs in the sandbox; a new bundle ID would get a new, empty container, theme library and settings would be gone, and the app would not be allowed to read the old container. Nobody sees the bundle ID; it changes only with a real identifier instead of `com.example`.

Earlier ADRs speak of "Access Deck"; the same app is meant.
