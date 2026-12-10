# Dev Deck

Dev Deck ("HTML slides. Accessibility first.", ADR 0017) is a native macOS app for developers to build accessible presentations, by hand or together with an AI agent.

The terms below are the canonical names in code, tests, commits and agent prompts, and they stay German (for example "Folientitel", "Befund"). The descriptions are in English. The English words of the user interface are in the table at the end.

## Language

### Präsentation (presentation)

**Deck**:
A presentation: an ordered sequence of slides with a language, its media and the copy of exactly one theme. Self-contained, so it works on any machine without the theme library.
_Avoid_: Präsentationsdatei, Projekt

**Slide**:
A single slide of a deck with exactly one slide title and optional speaker notes.
_Avoid_: Seite, Folie (in code and in prompts)

**Folientitel** (slide title):
The one level-2 heading (`<h2>`) of a slide, under which it appears in the slide overview and for screen readers. The `<h1>` belongs to the page the HTML export wraps around the slides (**Seitentitel**, ADR 0035).
_Avoid_: Slide-Name, Überschrift

**Unsichtbarer Folientitel** (hidden slide title):
A slide title with the class `visually-hidden`: not visible on the slide, but present for screen readers, the slide list, the HTML export and the text version. For slides without a visible heading, such as a quote or a large image. It satisfies the rule "Folientitel" like any other slide title.
_Avoid_: versteckter Titel, sr-only

**Speaker Notes**:
Notes on a slide that only the presenter sees.
_Avoid_: Kommentare, Notizen

**Regieanweisung** (stage direction):
A short hint in square brackets in the speaker notes, such as `[Pause]`, `[Demo]` or `[Klick]`. It appears in the editor and in the presenter view as a colored tag, and as plain text in the export. A Markdown link `[Text](address)` is not a stage direction.
_Avoid_: Cue, Marker, Tag

**Medium** (media item):
A file, for example an image, that lives in the deck and that slides refer to. Media are added, renamed and deleted in the media area on the right; renaming does not update references in slides.
_Avoid_: Asset, Anhang, Ressource

**Bild-HTML** (image HTML):
The finished `<img>` of a media item with `src` and the media item's text alternative as `alt` (decorative: `alt=""`; without a text alternative `alt` is missing, so the rule "Textalternativen" asks for it), to copy into a slide's HTML.
_Avoid_: Snippet, Embed-Code

**Aktives Deck** (active deck):
The deck in the frontmost Dev Deck window when the agent calls a tool.
_Avoid_: aktuelles Dokument

### Erscheinungsbild (appearance)

**Theme**:
The shared appearance of a deck: a complete set of values for the token schema. It is created and edited only in the theme library; a deck picks one.
_Avoid_: Template, Vorlage, Design

**Token**:
A named design value of a theme, such as a text, background, syntax or chart color. Internal: slides are styled through classes, not tokens (ADR 0019); the theme editor shows title and description.
_Avoid_: Variable, Stilwert

**Typo-Skala** (type scale):
A theme's font sizes from a base size (`--size-base`, slide pixels) and a ratio (`--size-scale`); they give the size steps (ADR 0018). When the base size changes, everything grows with it.
_Avoid_: Schriftgrößen-Tokens (einzeln), Type Scale

**Größenstufe** (size step):
One step of the type scale in T-shirt sizes: `sm`, `md`, `lg`, `xl`, `2xl`, `3xl`, `4xl`. In slides as the class `size-xl`, internally as the token `--size-xl`. Belongs to no HTML element; the scaffold decides which step text and headings get. Changes only the look, never the structure.
_Avoid_: Überschriftengröße, `size-h1` … `size-text`, `s`/`m`/`l`

**Gestaltungsoption** (design option):
A choice among a few possibilities with which a theme sets the look of a layout or a building block, such as background, alignment or the style of the numbers. Uses only tokens; no CSS of its own (ADR 0009). If a theme lacks it, its default value applies.
_Avoid_: Master, Folienmaster, Layout, Stil (allein)

**Untertitel** (subtitle):
A short addition to the slide title, in a group with it: `<hgroup><h2>…</h2><p>…</p></hgroup>`. Every paragraph in the group is a subtitle, before or after the title; it follows from the structure, without a class (ADR 0022, 0072). Semantically a paragraph, not a heading.
_Avoid_: Subheadline, Unterüberschrift, h2 als Untertitel

**Dachzeile** (kicker):
A short line above the slide title, such as "Part 2" on a section slide. Semantically a paragraph, not a heading, so it does not break the heading order.
_Avoid_: Oberzeile, Unterüberschrift, Kicker, Eyebrow

**Geschützter Export** (protected export):
An HTML export, a text version or a PDF with a password (ADR 0011). HTML and text version are then each one encrypted HTML file that decrypts in the browser after the password is entered; the PDF has only a password to open, no usage restrictions.
_Avoid_: Passwort-ZIP, gesperrter Export

**Hintergrund** (background):
How a slide is backed: in the theme per layout (color, gradient or image) and on the single slide as an exception in the tab "Hintergrund" (like the theme, color, gradient or image). A color is a theme color (a reference to the token) or a custom color; the app chooses the text colors automatically and checks the contrast everywhere (ADR 0012).
_Avoid_: Folienhintergrund (für die Hintergrundfarbe des Themes), Background-CSS

**Hintergrundbild** (background image):
A background of the kind image: a decorative media item, edge to edge behind a slide's content, either filling or fitting, on every slide type (ADR 0015). The theme can bring an image per layout; a slide set to "like the theme" shows it, and a slide's own image takes precedence (ADR 0028). The scaffold inserts it as `<img class="background" alt="">`. Contrast is secured by "soften image" (a veil with an opacity computed for the worst case, a default per area in the theme, overridable per slide) or, on title slide, section and statement, by the title in a box (class `box`); with neither, the app checks the text against the image (rule "Text auf Bild", ADR 0029).
_Avoid_: Wallpaper

**Video**:
A media item (MP4, MOV, M4V) inserted as an element in a slide's content, never as a background. With sound it needs captions and a statement about audio description; without sound (`muted`) a description (rule "Videos", ADR 0014).
_Avoid_: Clip, Film

**Untertitel-Datei** (captions file):
A WebVTT file (`.vtt`) that gives a video with sound its captions (`<track kind="captions">`). Belongs to its video and appears only in its details. Not to be confused with a slide's subtitle.
_Avoid_: Subtitle-Datei, Caption-Datei

**Audiodeskription** (audio description):
A spoken description of what is visible in the video but not audible (WCAG 1.2.5). The slide states whether it is not needed or is contained in the sound (`data-audio-description`).

**Standbild** (poster frame):
The first frame of a video, which the app creates when the video is added (`poster`). Belongs to its video and appears in the PDF and while the video is not playing.

**Platzhalterbild** (placeholder image):
A gray image with an image symbol that the app shows while editing when the theme provides an image for a layout but the slide has not chosen one yet. Never appears in presenting or export.
_Avoid_: Dummy-Bild

**Token-Schema** (token schema):
The set of token names, fixed by the app and not extensible by the user, with their default values, including which foreground tokens sit on which background tokens. Grows with new app versions; if a theme lacks a token, its default value applies.
A token can **inherit** from another: without its own value, the other's value applies (for example `color-border` from `color-text-muted`), so existing themes keep their look when new tokens are added.
_Avoid_: Theme-Struktur

**Standardwert** (default value):
The value the token schema gives a token, which applies as long as a theme does not set it itself.
_Avoid_: Fallback, Default (im UI)

**Theme-Bibliothek** (theme library):
The app-wide collection of all of a user's themes, edited in Settings. It always contains the fixed themes "Hell" and "Dunkel" (ADR 0025) as well as "Use Case", "Terminal", "Studio", "Weich" and "Signal" (ADR 0075, 0079); they can be duplicated but not changed.
_Avoid_: Theme-Galerie

**Theme-Kopie** (theme copy):
The unchanged version of a library theme that a deck carries in itself, with its origin (which theme, which version). Makes the deck usable without the library.
_Avoid_: lokales Theme, Deck-Theme

**Theme-Update**:
The explicit replacement of a deck's theme copy with the newer version from the library.
_Avoid_: Sync

### Developer-Inhalte (developer content)

**Code-Block** (code block):
Source code on a slide, as text with syntax highlighting in theme colors.
_Avoid_: Snippet, Codebild

**Code-Hervorhebung** (code highlighting):
Highlighting certain lines of a code block step by step during the talk. Lines that are not highlighted keep their full contrast.
_Avoid_: Line-Highlighting, Code-Animation

**Schritt** (step):
One state of the code highlighting: the lines of a code block that are highlighted together. The steps of a slide follow one another across all its code blocks.
_Avoid_: Fragment, Build

**Schrittfehler** (step error):
A step specification that cannot be read or points to a line the code block does not have. Not a finding, but blocks agent changes.
_Avoid_: Fehler (allein)

**Element**:
A piece of HTML that you insert at the cursor position of a slide via "Insert", such as a list, image, table, code block, box or columns, with accessible markup and placeholders. After insertion it is ordinary HTML. Unlike a layout it does not fill a whole slide.
_Avoid_: Snippet, Komponente, Insert

**Hervorhebung** (highlight):
A spot or an entry that `<mark>` highlights: in text as a marking, directly in an entry of a building block as a highlighted box. Screen readers announce it (ADR 0024).
_Avoid_: Akzent (als Klasse), Highlight-Klasse

**Baustein** (building block):
A predefined graphical presentation of a list or a section, selected by class: flow (`flow-horizontal`, `flow-vertical`, boxes with arrows), group (`group-horizontal`, `group-vertical`, boxes without arrows), hierarchy (`hierarchy`, tree), cycle (`cycle`), pyramid (`pyramid`, levels), matrix (`matrix`, 2×2 table), comparison (`comparison`, table) or box (`box`); `<mark>` directly in an entry highlights it (ADR 0024, 0041). Class names are English, the domain terms stay German. The content remains text and is therefore accessible without a text alternative. Whether `ol` or `ul` says whether the order matters; the look is determined by the class alone.
_Avoid_: SmartArt, Form, Shape

**Diagramm** (chart):
A bar or donut chart, written as a table with `<caption>` and header cells and a class (`chart-bar`, `chart-bar-horizontal`, `chart-bar-stacked`, `chart-donut`). The scaffold draws the SVG from it in theme colors and leaves the table for screen readers (ADR 0042). A donut shows a total in the middle if the table has a `<tfoot>` row (ADR 0056).
_Avoid_: Chart, Grafik, Bild

**Vorlage** (layout):
The scaffold of a whole new slide, slide type and content with placeholder text, from which every new slide arises, in the order of the gallery: title slide, agenda, section, statement, full image (ADR 0027) and blank, only title and subtitle (ADR 0037, 0049). Every new slide has title and subtitle where the layout provides one. After insertion the content is ordinary HTML; a layout is never applied to an existing slide, but the slide type can be switched.
_Avoid_: Template, Master, Folienmaster

**Vollbild** (full image):
A framed slide (slide type) with an image that fills the whole slide (`<figure>` without a class; the scaffold marks it, ADR 0050). The image is content with a text alternative, the title only for screen readers; a caption goes in the box (ADR 0027).
_Avoid_: Hintergrundbild (das ist immer Dekor), Full-Bleed

**Folienart** (slide type):
A property of a slide: free (internally `standard`), title slide, agenda, section or statement (ADR 0016, 0047). Determines how the scaffold wraps the content and which design of the theme applies; it is not in the HTML. Can be switched without changing the HTML.
_Avoid_: Folientyp, Layout, Master

**Gerahmte Folie** (framed slide):
A slide of the slide type title slide, agenda, section or statement. Its layout (alignment, vertical position, size, numbers) is set by the theme alone; layout classes in the HTML have no effect there (ADR 0047).
_Avoid_: Fester Folientyp

**Freie Folie** (free slide):
A slide of the slide type free. There the HTML decides the arrangement with classes (`columns`, `push-…`); the theme supplies only tokens (ADR 0047).
_Avoid_: Standardfolie, Leerfolie

**Agenda**:
A framed slide: `<h2>Agenda</h2>` and an ordinary list in which each item has a main text and optionally a sub line (`<li>Main text<p>Sub line</p></li>`). The layout creates every item with a sub line so you find it; you delete it where you do not need it. If no item has a sub line, the main text gets larger. The theme chooses direction (vertical or horizontal), for horizontal the structure (number left or above) and width (by content or equal), counting style, a free number format with `{n}`, size, color and font of the number, and a background of color or gradient (ADR 0047, 0053).
_Avoid_: Inhaltsverzeichnis

**Spalten** (columns):
Content side by side: `columns` in equally wide columns (wraps when there are many elements), `columns-2-1` and `columns-1-2` with fixed proportions, each digit one column (ADR 0024). Directly under the title they fill the height.
_Avoid_: Raster, Grid, Split, Kacheln

**Hinweis** (callout):
A tinted box for info, success, warning or error (`<div class="callout-warning">`): surface and stripe or border in the variant's color, text in the text color. The app puts a symbol in front that names the variant for screen readers too (ADR 0026); the text itself carries no label.
_Avoid_: Alert, Admonition, Akzentbox

**Textalternative** (text alternative):
The verbal equivalent of an image: a short description in the alt attribute. A media item can bring a text alternative as a default; it goes into `alt` through the image HTML and is independent afterwards, so later changes to the media item change no slide.
_Avoid_: Alt-Text (nur für die Kurzbeschreibung eines Bildes), Bildunterschrift

### Barrierefreiheit (accessibility)

**Regelwerk** (rule set):
The rules every slide is checked against: the automatically checkable part of WCAG 2.1 AA (EN 301 549), equally for manual and agent changes. The rules have titles and a stable identifier, no numbers, and are grouped by topic (ADR 0034). Each has a **Prüfart** (type of check): automatic, partial or to be checked by yourself. Separate from them are **Schreibhilfen** (writing aids): guidance for the agent only, without a finding.
_Avoid_: Linter, Checkliste

**Befund** (finding):
A concrete violation of a rule of the rule set by a slide or by the deck as a whole. It has a level: **Verstoß** (violation; proven, blocks the agent and warns before presenting and export) or **Hinweis** (note; the app cannot judge it reliably, the user decides; neither block nor warning), ADR 0031, 0039. Not to be confused with the notice bar in the theme.
_Avoid_: Fehler, Warnung, Issue

**Verweisfehler** (broken reference):
A reference in a slide to a media item that does not exist in the deck. Not a finding, because it breaks no rule of the rule set, but it blocks agent changes likewise.
_Avoid_: kaputter Link, Broken Link

### KI-Unterstützung (AI support)

**Agent**:
Claude in Claude Desktop or Claude Code, which reads and changes the active deck through Dev Deck's tools and cannot apply a change that has a finding.
_Avoid_: Bot, Copilot, KI

**Chat**:
A conversation with the agent in Claude Desktop or Claude Code. Belongs to no deck and does not live in Dev Deck.
_Avoid_: Session, Konversation

**Agent-Auftrag** (agent task):
A chat message together with all the changes the agent then makes to exactly one deck; every change is applied immediately while the deck stays editable.
_Avoid_: Prompt, Anfrage

**Schreibkonflikt** (write conflict):
An attempt by the agent to write to a slide that has changed since it last read it, or to a text passage that no longer exists. It is rejected; the agent reads again and retries.
_Avoid_: Merge-Konflikt, Kollision

### Vorführen und Weitergeben (presenting and sharing)

**Präsentieren** (present):
Showing a deck full screen within the app.
_Avoid_: Abspielen, Slideshow

**Presenter-Ansicht** (presenter view):
The presenter's view with current and next slide, speaker notes, time and position; with two screens on their own, otherwise switchable.
_Avoid_: Referentenansicht

**Fernbedienung** (remote control):
A compact page on the local network with which an iPhone or another device moves forward and back while presenting, ends the talk after a short countdown and shows position and time (ADR 0020, 0064). The QR code only opens the page; only someone who enters the remote's PIN may control. The app generates the PIN.
_Avoid_: Remote, Clicker

**Publikumsansicht** (audience view):
The current slide full screen for the audience, in the current step of the code highlighting.
_Avoid_: Beamer-Ansicht, Slideshow

**HTML-Export** (HTML export):
The accessible version of a deck that plays in the browser, with all theme values.
_Avoid_: Web-Export, Quellcode-Export

**Visueller Export** (visual export):
An export as PDF, explicitly not accessible and by default together with a text version.
_Avoid_: Druckversion, PNG-Export

**Textfassung** (text version):
The accessible companion text to a visual export: a single HTML file without styling with all slide titles, contents and text alternatives in reading order; images appear in it as their text alternative. It contains speaker notes exactly when they are also in the PDF.
_Avoid_: Transkript, Handout

## English user interface

Terms of the English interface (ADR 0013). Code and glossary terms stay German; only the interface uses these words.

| German | English |
|---|---|
| Deck | Deck |
| Slide / Folie | Slide |
| Folientitel | Slide title |
| Unsichtbarer Folientitel | Hidden slide title |
| Speaker Notes | Speaker notes |
| Regieanweisung | Stage direction |
| Medium / Medien | Media item / Media |
| Textalternative | Text alternative |
| Theme, Token | Theme, Token |
| Theme-Bibliothek | Theme library |
| Typo-Skala | Type scale |
| Größenstufe | Size step |
| Gestaltungsoption | Design option |
| Vorlage | Layout |
| Folienart | Slide type |
| Gerahmte Folie | Framed slide |
| Freie Folie | Free slide |
| Spalten | Columns |
| Untertitel | Subtitle |
| Dachzeile | Kicker |
| Hintergrund, Hintergrundbild | Background, Background image |
| Platzhalterbild | Placeholder image |
| Element | Element |
| Hinweis (Info, Erfolg, Warnung, Fehler) | Callout (Info, Success, Warning, Error) |
| Baustein | Building block |
| Diagramm | Chart |
| Hervorhebung | Highlight (`<mark>`) |
| Code-Block, Code-Hervorhebung, Schritt | Code block, Code highlighting, Step |
| Video, Untertitel-Datei, Audiodeskription, Standbild | Video, Captions file, Audio description, Poster frame |
| Regelwerk | Rules |
| Befund | Issue |
| Verweisfehler | Broken reference |
| Schrittfehler | Step error |
| Agent, Agent-Auftrag | Agent, Agent task |
| Schreibkonflikt | Write conflict |
| Präsentieren | Present |
| Presenter-Ansicht, Publikumsansicht | Presenter view, Audience view |
| Fernbedienung, PIN der Fernbedienung | Remote control, Remote PIN |
| HTML-Export, Visueller Export | HTML export, Visual export |
| Textfassung | Text version |
