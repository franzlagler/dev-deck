---
status: accepted
---

# Light and Dark as bundled themes

The app ships two fixed themes as a pair: **Light** and **Dark**. Both follow the style of a code editor such as Xcode: SF Pro and SF Mono, title at the bottom left, section with `// Part 2` in the code font, agenda with `//`, boxes and code blocks with a fine 2 px border, system blue as the accent and syntax colors as in an editor's default schemes. Light and Dark differ only in their colors; their design options are identical, so a deck can switch without surprises. It is a style, not a replica – the name mentions no brand.

Light replaces "Standard", Dark replaces "Editor". The identifiers remain (`standard`, `editor`) so that decks find their theme again; both are at version 2, so decks with an older copy are offered the new look as an update instead of being switched without asking. "Editor" also collided with the app's theme editor.

The values are stated explicitly in the themes. The default values of the token schema stay unchanged: custom themes and deck copies built on them keep looking as before.

Callouts get a selectable style (token "Callout style", callout style): **stripe** on the left as before (default) or **border**, a fine line all around in the variant's color. Light and Dark use the border.

## Consequences

The names of the fixed themes are translated in the interface. Every color of Light and Dark must pass the contrast check (test "Bundled themes", bundled themes). Rejected: changing the look through the schema's default values – that would have switched every deck on opening.
