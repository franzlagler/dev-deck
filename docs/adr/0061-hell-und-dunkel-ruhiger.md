# 0061 – Hell and Dunkel calmer

**Decision:** Changes ADR 0025 and 0060 for the pair Hell and Dunkel (version 4). They stay designed the same, only the colors differ.

- Section and Statement in `2xl` instead of `3xl`; the Statement is centered.
- The Dachzeile (kicker) of the Section in the text font instead of the code font.
- The Agenda counts with "1.", "2." in the accent color and small size, in the text font, vertical; the character "//" is dropped. Only Dunkel sets the numbers in the heading color: the accent blue reaches 3.5 : 1 on anthracite, text needs 4.5 : 1.
- Callouts with a stripe instead of a border. Boxes, callouts and code blocks have no border (`border-width` and `code-border-width` 0 px); the surface delimits. Lines stay 2 px.

**Why:** The values come from fine-tuning in the theme editor (ADR 0060) and are calmer than the first draft in the style of a code editor. The contrast check of the bundled themes remains a condition.

**Consequences:** Decks with a copy of Hell or Dunkel are offered the update.
