---
status: superseded by ADR 0080
---

# English as a second language: app follows macOS, deck follows its language

Access Deck exists in German and English. There are three kinds of text, treated differently:

1. **User interface of the app** (menus, dialogs, settings, VoiceOver announcements of the app): String Catalog (`App/Localizable.xcstrings`), source language German, English as translation. The language follows macOS – system language or the per-app language from System Settings → General → Language & Region. There is no separate switch in the app.
2. **Messages of the domain logic** (findings, broken references, step errors): appear in the interface and therefore also follow the app language; own String Catalog in the Swift package.
3. **Texts in the deck itself** (`aria-roledescription`, "Folie 3 von 12", controls and announcements of the HTML export, text version, notes pages in the PDF, placeholders of new slides): follow the **language of the deck**, not the app. An English deck must say "Slide 3 of 12" in the screen reader even if the app runs in German (WCAG 3.1.1/3.1.2). These texts are in a table in the domain logic (`DeckTexts`), not in the String Catalog, because the catalog knows only the app language. German for `de` and `de-*`, otherwise English.

A new deck gets the language of the app as its default (unless another is chosen in the settings).

Code, identifiers, comments, tests, commits and the glossary stay German. The English terms of the interface are in the glossary under "English user interface". (Superseded by ADR 0080: everything is English now.)

The agent (system prompt, descriptions of the MCP tools, log lines) stays German for now: Claude understands it and answers in the user's language.

## Consequences

New texts in the interface need an English translation in the String Catalog; new texts in the deck need an entry in `DeckTexts` for both languages. Texts that go into a view as `String` instead of as a literal must be localized explicitly (`String(localized:)`), otherwise they stay German.
