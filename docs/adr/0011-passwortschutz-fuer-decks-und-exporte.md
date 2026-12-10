---
status: deferred – decks (slice 21) and exports (slice 22) built and taken out for now
---

# Password protection for decks and exports

**Decks** can be protected with a password as in Keynote (File ▸ Set Password …), optionally with Touch ID to open. The package is then stored encrypted (AES-256-GCM, key derived from the password via PBKDF2 with 600,000 iterations); without the password, slides, notes, media and theme are not readable. As long as a deck is locked, the agent cannot reach it either. Touch ID uses a keychain item that is released only after user confirmation.

**Exports** get "Mit Passwort schützen" (protect with password) in the export dialog. The HTML export and the text version (Textfassung) then each become **one encrypted HTML file**: the source contains only the encrypted content (including CSS, script and images); a small script decrypts it in the browser with the entered password (Web Crypto, AES-256-GCM, PBKDF2 600,000). The PDF gets a password to open, but **no usage restrictions** – locks such as "copying forbidden" also block screen readers.

Accessibility of the password prompt: visibly labeled field with focus on opening; pasting and password managers allowed (WCAG 2.2, 3.3.8); error messages are announced; no time limit, no lockout after failed attempts; after unlocking, focus on the title and an announcement. After decryption, the content is identical to the unprotected export.

Rejected: encrypted ZIP files – ZipCrypto (built into macOS) is considered broken; AES ZIPs often need an extra program on the recipient's side, whose operation we do not control. Also rejected: a password only for PDFs without a text version (contradicts ADR 0008).

**Touch ID** needs a keychain entry that macOS releases only after user confirmation; macOS allows that only for apps signed with an Apple developer team. As long as Access Deck is signed only locally ("ad hoc"), only the password would work.

**Status:** Both are built and tested but taken out for now – decks in commit `0398b4f` (removed by revert), exports in the git stash "Scheibe 22 Geschützte Exporte (zurückgestellt)".

## Consequences

Protected HTML exports and text versions need JavaScript; the promise "usable without JavaScript" applies only to unprotected exports. The strength depends on the password – the export dialog points out passwords that are too short. A forgotten deck password cannot be recovered.
