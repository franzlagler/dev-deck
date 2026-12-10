---
status: accepted (supersedes ADR 0013)
---

# 0080 – English as the source language, German as a translation

Supersedes ADR 0013 ("English as a second language"), which made German the source language of the app and the repo and English the translation.

## Context

ADR 0013 kept code, identifiers, comments, tests, commits, the glossary and the agent's texts in German, and added English as a translation of the interface. Over time this split got in the way: the repo is meant to be readable and contributed to by people who do not read German, the agent talks to Claude in English most of the time, and every new concept needed a German name plus an English UI word that had to be kept in sync (glossary table "Englische Oberfläche").

## Decision

**Everything is English; German exists only as a translation of the user interface.**

- **Repo:** code, identifiers, comments, tests, commit messages, `CLAUDE.md`, `CONTEXT.md`, ADRs, docs, scripts and example decks are English.
- **UI source language:** English. The source texts in the code, in `App/Localizable.xcstrings` and in the domain logic are English; the German texts are translations. German lives only in `Core/Sources/Resources/de.lproj` (messages and names of the domain logic) and in `App/Localizable.xcstrings` (interface of the app). The language still follows macOS; there is no switch in the app. The test `EnglishTextsTests` checks that the German translations exist.
- **Glossary:** `CONTEXT.md` is English. Every term has its English name, which is the identifier in code, and a "German UI term" note with the word used in the German interface.
- **Deck texts:** unchanged from ADR 0013: texts inside the deck (`aria-roledescription`, "Slide 3 of 12", controls of the HTML export, text version, PDF notes pages, placeholders of new slides) follow the language of the deck and live in `DeckTexts`. German for `de` and `de-*`, otherwise English.
- **Agent:** tool names, tool descriptions, JSON keys, messages and the instruction to the agent are English.

## The hard break

This is a hard rename without a compatibility layer. All of the following were translated:

- **Swift identifiers** and file names (for example `Regelwerk` became `RuleSet`/`Rules`, `Befund` became `Finding`, `Folienart` became `SlideType`, `Vorlage` became `SlideLayout`, `Decktexte` became `DeckTexts`).
- **Format keys:** the keys in `manifest.json`, `theme.json` and the per-slide background file (for example `language`, `identifier`, `values`, `design`, `backgrounds`, `kind`, `colors`, `direction`, `display`).
- **Package layout:** the folders and files of a deck package (`media/`, `theme-images/`, `<id>.notes.md`, `<id>.background.json`) and of the HTML export (`style.css`, `controls.js`, `media/`, `fonts/`).
- **MCP tools and routes:** `context_read`, `slide_read`, `slide_create`, `slide_replace`, `slide_write`, `slides_arrange`, `slide_delete`, `slide_type_set`, `background_set`, `media_list`, `notes_read`, `notes_write`, `theme_read`, `rules_read`, `deck_overview`, `language_set`; JSON keys such as `slide_title`, `reference_errors`, `write_conflict`, `used_in`, `deleted`, `to_check`; the remote-control commands (`next`, `back`, `end`) and the connection file `~/.devdeck/connection.json`.
- **Bundled themes:** "Light", "Dark" and "Soft" are the names of the former "Hell", "Dunkel" and "Weich"; their identifiers stay as they were where an identifier already existed (ADR 0025).
- **Scripts and docs:** `scripts/install.sh`, `scripts/claude-desktop-register.sh`, `docs/agent-setup.md`, `docs/beta-0.9-known-gaps.md`, and the ADR file names.

## Consequences

- **Old files may not open.** Decks, themes and agent setups created before this change use the old German keys and file names. They are not migrated and may not open or may open empty; this is accepted. Whoever needs an old deck converts it by hand. The agent setup has to be repeated: the tool names changed, so existing Claude Code or Claude Desktop entries keep working (they only name the helper program), but saved prompts that name German tools no longer apply. The connection file moved to `connection.json`.
- **Example decks adapted:** `Examples/Demo.devdeck` and `Examples/Accessibility.devdeck` were converted to the new format.
- **Historic ADRs keep their content.** ADRs 0001 to 0079 are not rewritten. Where they name code, format or tool names, the English names are used; German UI texts in them were replaced by their English source texts. ADR 0013 stays as the record of the old policy and is marked superseded.
- **New texts:** every new UI text is written in English and gets a German translation in the same change.
- **German remains a first-class UI language** and a language for the export (ADR 0066); only the source of truth moved.
