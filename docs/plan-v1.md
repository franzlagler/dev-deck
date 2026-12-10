# Plan Version 1

_Historical plan from the time of "Access Deck"; file extension, helper program and bundle ID are named differently today (ADR 0017, 0063)._

Version 1 is built in vertical slices. Each slice delivers a small piece of functionality that can be demonstrated in the app, through all layers (package, app shell, tests), and is only started once the previous one is finished. For terms see `CONTEXT.md`.

## Regelwerk numbering

> Numbers as at planning time; since ADR 0033 they are gapless (9→8, 10→9, 12→10, 13→11, 15→12, 16→13).

| # | Rule | from slice |
|---|---|---|
| 1 | Every Slide has exactly one Folientitel (slide title); without a visible title as `<h1 class="visually-hidden">` | 0 |
| 2 | Headings do not skip a level | 2 |
| 3 | Every image has an `alt` – a text alternative or `alt=""` for purely decorative images (no `role` needed) | 2 |
| 4 | Contrast of the theme tokens (text ≥ 4.5:1, large text ≥ 3:1) | 5 |
| 5 | The deck has a language | 2 |
| 6 | Links have a descriptive text | 2 |
| 7 | Tables have header cells | 2 |
| 8 | ~~Code is text, not an image of code~~ – cannot be checked unambiguously, so not a rule but a fixed instruction in the agent's system prompt | 4 |
| 9 | Animations respect reduced motion | 2 |
| 10 | Slide colors come from tokens only | 5 |
| 11 | ~~Every diagram has a text alternative~~ – dropped: instead of Mermaid diagrams there are Bausteine (building blocks) that remain text | – |
| 12 | Background: no `<img class="background">` in the HTML; for color and gradient, one font color group of the theme is enough at every point (ADR 0012). Background images on all Folienarten (slide types), contrast via box or veil (ADR 0015) | 16, 24, 27 |
| 13 | Videos: always `controls`; `autoplay` only with `muted`; with sound, captions (`<track kind="captions">`) and a statement about audio description (`data-audio-description`); without sound, a description (ADR 0014) | 17 |
| 14 | Tinted notes (`callout info/success/warning/error`) begin with a visible label (`<strong>` or heading) – color alone is not enough (WCAG 1.4.1) | 28 |
| 15 | The Folienart (title slide, Section, Statement) is a property of the Slide; the classes `title-slide`, `section`, `statement` do not appear in the HTML (ADR 0016) | 29 |

## Slices

### 0 – Tracer bullet ✅
Open an `.accessdeck` (today `.devdeck`, ADR 0017) with a manifest and one Slide, display the Slide rendered, check rule 1 and show a Befund (finding).
- Swift package, XcodeGen project, `DocumentGroup`, WKWebView preview
- Regelwerk skeleton with exactly one rule
- **Done when:** A Slide without a Folientitel shows a Befund; with a Folientitel it disappears.

### 1 – Editing Slides ✅
Slide overview, create, delete and reorder Slides; edit a Slide's HTML by hand with live preview; undo.
- **Done when:** A deck can be created entirely by hand, saved and reopened.

### 2 – Regelwerk ✅
Rules 2, 3, 5, 6, 7, 9; Befunde marked on the Slide and in the Slide overview, deck Befunde (e.g. rule 5) above the Slide overview.
- **Done when:** Every rule has tests for violation and non-violation, and Befunde update while typing.

### 3 – Media ✅
Folder for media in the deck package; copy images into the deck by drag and drop or dialog; Slides refer to them relatively; the preview resolves these references; references to missing media are reported.
- **Done when:** An image dragged into the deck appears in the preview, and the deck shows it on another computer as well.

### 4 – Agent via MCP ✅
Access Deck offers the agent tools as an MCP server; Claude Desktop and Claude Code start the helper program `accessdeck-mcp` for this, which talks to the app over a local connection protected by a secret (ADR 0005). Instructions to the agent with the fixed requirement "code always as a code block, never as an image" (replaces rule 8) and a tool for the current context (selected Slide, Befunde). Agent tools: read, create, replace by text passage, fully write, reorder and delete Slides; change the deck language; read media and Befunde (it may not remove media). Write lock on Befunde and reference errors with self-correction; write conflicts instead of a deck lock, no undo of its own (ADR 0002). The agent acts on the active deck.
- **Done when:** In Claude Desktop and Claude Code, "Create a slide about X" produces a Slide without Befunde in the open deck, and a simultaneous change by the user to the same Slide is not lost.

### 5 – Theme ✅
Fixed, extensible token schema with default values (table in the Core: 8 colors, 3 fonts, 4 font sizes, 3 spacings, 2 radii); every deck has a theme (new: „Standard“); theme editor with live contrast; minimum font size 24px as an input limit in the editor (no Befund); rule 4 (contrast of the token pairs) and rule 10 (colors only from tokens). Agent tool for reading the theme.
- **Done when:** A theme with too little contrast is reported as a Befund, and so is a Slide with a fixed color.

### 6 – Theme library ✅
App-wide theme library under Einstellungen → Themes (also Format → Themes verwalten …): list with New, Duplicate, Rename, Delete; editor with sample Slide and contrast overview; „Standard“ fixed and unchangeable. The deck chooses via a theme gallery (preview cards with names) in the toolbar and carries an unchanged theme copy with its origin (identifier, version); a notice bar in the deck window reports theme update, foreign theme and contrast problems; foreign or deleted themes can be adopted into the library. No theme editor and no theme row in the deck.
- **Done when:** A changed library theme changes an existing deck only after the theme update.

### 7 – Code blocks ✅
Syntax highlighting with bundled highlight.js via JavaScriptCore in the Core (JavaScript in the WebView stays off); the Slide contains only `<pre><code class="language-…">` with plain code, colored when displayed. Five syntax tokens (keyword, string, number, function, comment) with 4.5 : 1 on `--color-surface`, comments additionally in italics. Dialog „Code-Block einfügen“ (choose language, insert code unchanged, it is escaped). The HTML editor becomes a native text field with syntax highlighting in its own Xcode-like colors for light and dark, independent of the deck theme.
- **Done when:** Code blocks appear highlighted in theme colors and remain readable text for screen readers, and the HTML in the editor is colored.

### 7b – HTML completion ⏸ postponed
Too error-prone in the first implementation and not part of Version 1 for now. The state is in the Git stash "Scheibe 7b HTML-Vervollständigung".

Suggestions in the HTML editor: elements after `<`, attributes in the tag, automatically closing tags, values for `class` (layout, styling and language classes) and `src` (the deck's media). Suggestions deliver accessible HTML right away (e.g. `img` with `alt`, `table` with `<th>`).
- **Done when:** An image, a table and a code block can be inserted without Befunde via completion, entirely by keyboard.

### 8 – Code highlighting ✅
Steps via `data-steps="2 | 3-5 | 7, 9"` on the code block; dialog „Code-Block einfügen“ with line list and „Auswahl als Schritt“ (new blocks only). Highlighted lines with an accent bar and bold type, other lines are not dimmed (contrast). Preview with step bar (⌥⌘← / ⌥⌘→) and announcement for VoiceOver; step errors as a note, they block agent changes.
- **Done when:** A code block with steps can be clicked through in the preview, and the announcement is audible with VoiceOver.

### 9 – Bausteine ✅
Graphical display of lists via classes (list principle like SmartArt): flow (`flow`, horizontal or `vertical`, boxes with arrows), group (`group`, boxes without arrows), hierarchy (`hierarchy`, nested list as a tree) and box (`box`); `accent` highlights an entry. `ol` and `ul` look the same. Colors from existing tokens, arrows silent for screen readers, lists keep their announcement (`role="list"`). Cycle and timeline later. Mermaid diagrams were dropped, the state is deleted.
- **Done when:** A flow from a numbered list appears as boxes with arrows, a nested list as a tree, and VoiceOver reads both out as a list without arrows.

### 10 – Presenting ✅
Speaker notes as a separate file per Slide (`<id>.notizen.md`), tab „Notizen“ in the editor, agent tools `notizen_lesen`/`notizen_schreiben`. Presenting (⌥⌘P) from the selected Slide: two screens with audience and presenter view (S swaps), one screen with P to toggle. Keys: → / Space / Page Down next (code steps first), ← / Page Up back, Home/End, number + Enter, B black, Esc. Announcement of every change for VoiceOver; warning before starting if there are open Befunde, reference or step errors.
- **Done when:** A deck can be presented completely by keyboard.

### 11 – HTML export ✅
Folder with `index.html`, `stil.css` (theme values in `:root`), `steuerung.js` and `medien/`; export via ⇧⌘E with a warning about open problems. On opening, reading mode (all Slides one below the other, notes underneath, fully usable without JavaScript), with F or a button presentation mode (one Slide, code steps, N for notes, Esc back). Code colors baked in, announcements via a live region, Slide anchors `#folie-3`.
- **Done when:** The export runs offline in the browser and is fully operable with VoiceOver.

### 12 – Visual export ✅
PDF, marked as not accessible; text version as a single HTML file without styling, included by default and can be deselected (ADR 0008); warning about open Befunde. In the export dialog: „Eine Seite pro Folie“ (default) or „Eine Seite pro Schritt“; „Speaker Notes einschließen“ (off by default) applies to PDF and text version together. Pages without notes in 16:9 Slide format, borderless; with notes A4 portrait, Slide on top, notes below, long notes continue on following pages. With a text version, a folder „<Titel> – PDF“ is created with „<Titel>.pdf“ and „<Titel> – Textfassung.html“; without it only the PDF file.
- **Done when:** The PDF shows every Slide as its own page, and the included text version contains all Folientitel, contents and text alternatives – speaker notes exactly when they are also in the PDF.

### 13 – Vorlagen ✅
New Slides are only created from a Vorlage (template): the plus button (⌥⌘N) shows a gallery with previews in the current theme – Titelfolie, Agenda, Section, Titel + Inhalt, Zwei Spalten, Statement, Vollbild and Leer (ADR 0037). For Leer, Titel + Inhalt and Zwei Spalten, „Titel sichtbar“ switches between a visible and an invisible Folientitel (`visually-hidden`). Leer contains only the Folientitel. Layouts fill the height below the title; Statement shows the statement as a large, centered Folientitel; Section sits on the accent color; Agenda adopts the titles of existing Section Slides on insertion.
- **Done when:** Every Vorlage produces a Slide without Befunde, and the gallery is operable with keyboard and VoiceOver.

### 14 – Slide preview and media area ✅
The sidebar shows the Slides as thumbnails with a number like Keynote; Befunde and reference errors appear as badges, VoiceOver reads number, Folientitel and notes. Media is no longer on the left but in a collapsible area on the right (⌥⌘I): add (also by drag and drop), rename, delete (with confirmation if used), set text alternative or „rein dekorativ“, and copy image HTML. Renaming and later changes of the text alternative deliberately do not adjust Slides. The agent sees the text alternatives via medien_auflisten.
- **Done when:** An image can be added with a text alternative and inserted into a Slide via image HTML without a Befund arising.

### 15 – Styling options in the theme editor ✅
Besides the tokens, the theme editor gets an area „Vorlagen“ with a preview per area and its styling options (ADR 0009): Titelfolie, Titel + Inhalt (alignment and size of the Folientitel, color of the subtitle), Zwei Spalten (spacing, divider exactly in the middle), Section (background, alignment, title size, color and font of the eyebrow line), Statement, Agenda (bullet `1.` / `01` / `–` / custom character up to three characters, their color and font). Subtitles sit with the Folientitel in `<hgroup>` as `<p class="subtitle">`; the Vorlagen gallery has „Mit Untertitel“ for this. New color pairs enter the Regelwerk with their contrast pair; existing themes keep their current look via default values. Boxes have no styling options for now. Font sizes come from a type scale (ADR 0010): base size `--size-base` (40 px) and ratio `--size-scale` (default 1.333); subtitle and eyebrow line grow with the title size of their Vorlage, nested lists can become one step smaller per level (never below 24 px).
- **Done when:** The theme „Web Components UI Kit“ can be set up without custom CSS so that Titelfolie, Section, Agenda and subtitle match the Vorlage, and every combination is checked for contrast.

### 16 – Background image ✅
Titelfolie and Section can have a background image from the media (since slice 24 a property of the Slide, see there; set in the tab „Hintergrund“, by dragging a medium onto the preview or „Als Hintergrund der Folie verwenden“ in the media area), borderless behind the content. Styling option per Vorlage „Text auf Hintergrundbild“: **Kasten** (box; default; text on a surface in the surface color, positioned according to the alignment of the Vorlage) or **Schleier** (veil; surface color semi-transparent over the image, opacity automatically set for the minimum contrast in the worst case). Rule 12: A background image is always decorative (`alt=""`), at most one per Slide and only on Titelfolie or Section.
- **Done when:** A Titelfolie and a Section with a background image are legible in both variants in preview, presentation, HTML and PDF export, and the text version omits the image.

### 17 – Video as an element
Element „Video“ in the gallery (media): choose a video, with or without sound, caption file (WebVTT), statement about audio description, description. Rule 13 checks exactly what WCAG 2.1 AA requires (ADR 0014). Still image automatically on adding, key V while presenting, video and captions in the HTML export. Background video dropped. Images and videos fit themselves in: they shrink to the space below title and text (also in split columns), keep their aspect ratio, never grow beyond their natural size, the caption stays visible. Size classes and cropping not for now.

### 18 – Inserting elements ✅
The button „Einfügen“ in the toolbar (⌥⌘E) opens a list in the style of the Xcode library: search field (focus immediately in it, ↑/↓ select, Enter inserts), below it rows with symbol, name and short description, grouped: Text (list, numbered list, quote), Media (image, image with caption), Data (table, code block), Bausteine (box, note, flow, group, hierarchy) and Arrangement (columns). Simple elements come directly with placeholders; image (choose a medium, save a missing text alternative right at the medium) and table (rows, columns, caption, header row preselected, header column) ask in a small dialog, the code block uses its dialog (still also directly with ⌥⌘K). Insertion is at the last set cursor position in the Slide's HTML field, indented like the line; without a cursor at the end of the Slide. If the cursor is inside a tag, the element goes after its `>`, in a code block after `</pre>`. Afterwards the cursor is after the element. Headings and links are deliberately not elements.
- **Done when:** Every element can be inserted via search and Enter, lands at the cursor position or at the end, and none produces a Befund.

### 19 – Menu bar and toolbar ✅
Every toolbar action is also in the menu bar, with the same shortcut (modeled on Keynote): Ablage ▸ Exportieren (HTML ⇧⌘E, PDF ⌥⇧⌘E), Einfügen (Element … ⌥⌘E, all elements individually, code block ⌥⌘K, Medium hinzufügen …), Folie (Neue Folie … ⌥⌘N, up/down ⌥⌘↑/↓, delete Slide without shortcut), Format (Theme ▸ with checkmark, Themes verwalten … ⌥⌘T), Darstellung (show/hide media ⌥⌘I), Abspielen (Präsentieren ⌥⌘P). The toolbar: on the left New Slide, then Insert and Theme, then Present and Export, on the right Media; moving a Slide up/down only in the menu and by dragging.
- **Done when:** Every action is reachable via menu and shortcut, unavailable entries are grayed out, and no shortcut is assigned twice.

### 20 – Themes window and settings ✅
The theme library becomes its own window „Themes“ (Format ▸ Themes verwalten … ⌥⌘T, Window menu); renaming happens directly in the list (double-click, context menu, Enter key). The settings contain app-wide preferences: **Allgemein** (author name for exports, language and theme for new decks), **Agent** (allow access – off by default, then no connection runs; marking of the window when the agent is working; status and setup for Claude Code and Claude Desktop), **Editor** (font size of the HTML field), **Präsentieren** (screen for the audience, target time for the clock).
- **Done when:** Without allowed agent access no server runs; when the agent is working, the deck window shows this in color, as text and via VoiceOver announcement.
- **Also:** „Teilen“ (middle group of the toolbar, Ablage ▸ Teilen …) opens a window with HTML | PDF, the PDF options as checkboxes and „Sichern …“ and „Senden …“ (Mail, Messages, AirDrop via macOS).

### 21 – Password for decks ⏸ postponed
Built and checked, but taken out for now; state in commit `0398b4f` (removed by revert). Touch ID would additionally need signing with a developer team.
Ablage ▸ Passwort festlegen … / ändern … / entfernen; deck stored encrypted, opening with password or Touch ID (ADR 0011). Locked decks are invisible to the agent.
- **Done when:** A protected deck is unreadable on disk and opens only with password or Touch ID.

### 22 – Protected exports ⏸ postponed
Built and checked in the browser, but taken out for now; state in the Git stash "Scheibe 22 Geschützte Exporte (zurückgestellt)".
„Mit Passwort schützen“ in HTML and PDF export (ADR 0011): HTML export and text version each as one encrypted HTML file with an accessible password prompt, PDF with an open password without rights restrictions.
- **Done when:** Without a password no readable content is in any exported file, and with a password the content is identical and fully operable with VoiceOver.

### 23 – iPhone as a remote control
While presenting, a compact page on the local Wi-Fi (QR code, four-digit PIN generated by the app): position, time, Back and Next. Setting off by default, server only during the talk. ADR 0020.

### 24 – Background as a property of the Slide
Tab „Hintergrund“ next to HTML and Notizen: as in the theme, color, gradient (two colors; downward, to the right, diagonal, circular) or image (fill or fit, only Titelfolie and Section). Colors free, theme colors as suggestions; the app chooses the font colors (as in the theme or as on accent) and shows the contrast live, checked at every point for gradients. Stored as `slides/<id>.hintergrund.json`, older `<img class="background">` are adopted on opening. Agent: `hintergrund_setzen`, `slide_lesen` reports the background. ADR 0012.

### 25 – English
Interface in German and English, the language follows macOS (also per app in System Settings). Interface in the string catalog `App/Localizable.xcstrings`, messages and names of the domain logic in `Core/Sources/Resources/en.lproj`. Texts in the deck itself (`aria-roledescription`, „Slide 3 of 12“, controls of the HTML export, text version, PDF notes pages, new decks) follow the language of the deck (`Decktexte`). Agent texts stay German. ADR 0013.

### 26 – Token schema extended
New tokens: font weight, letter spacing and line height of headings and text respectively, code size, color and weight of borders and lines (plus a dedicated box border `color-box-border`, pure styling without contrast obligation because the surface delimits the box), own background and text for code blocks, tinted callout colors (info, success, warning, error: stripe and surface). Default values match the previous look; borders, code and callout surfaces inherit from existing tokens without their own value. Contrast pairs: borders 3 : 1 on the background, syntax and code text on the code background, text, links and headings on the callout surfaces. The callout variants themselves follow as a separate slice (with visible label, WCAG 1.4.1).

### 27 – Background image on all Folienarten
Statement gets the fill „Bild“ in the theme together with „Text auf Hintergrundbild“. Titel + Inhalt, Zwei Spalten and Agenda get „Hintergrundbild: Ohne | Bild“ with a veil over the whole Slide. On the Slide, „Bild“ is selectable everywhere. ADR 0015.

### 28 – Notes in four variants
Info, success, warning and error as tinted notes (surface, stripe on the left, text in text color) in the Einfügen window under Bausteine; the element sets the label in the language of the deck. Rule 14 checks them. The neutral callout in accent color is no longer offered (existing Slides remain displayed). In the theme editor, a warning sign at the affected token replaces the long contrast list.

### 29 – Folienart and lean class system
Folienart (Standard, Titelfolie, Section, Statement) as a property, switchable without HTML rebuild, agent tool `folienart_setzen`. Classes slimmed down: `columns` (+ `wide-left`/`wide-right`) instead of `split-*` and `tiles`, `box` instead of `surface`; migration on opening. Tables and all text and structure elements at full width, no width class. Rule 15. ADR 0016.

## Not in Version 1

Contrast check per element, PDF/UA, including code from files, live captions, changes across several decks in one agent task, video and audio as media.
