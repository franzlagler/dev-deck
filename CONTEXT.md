# Dev Deck

Dev Deck ("HTML slides. Accessibility first.", ADR 0017) is a native macOS app for developers to build accessible presentations, by hand or together with an AI agent.

English is the canonical language of this project (ADR 0080). The terms below are the canonical names in code, tests, commits and agent prompts; where a term has a type or identifier in the code, it is named after it. The user interface is English in the source and translated into German (ADR 0013, ADR 0080). Where the German word shown in the app differs from the English term, it is given in a "German UI term" note, so that people who read the German app can find the term. Nothing in code or docs uses the German terms.

## Language

### Presentation

**Deck**:
A presentation: an ordered sequence of slides with a language, its media and the copy of exactly one theme. Self-contained, so it works on any machine without the theme library.
_Avoid_: Presentation file, project

**Slide**:
A single slide of a deck with exactly one slide title and optional speaker notes.
_Avoid_: Page, Folie

**Slide title**:
The one level-2 heading (`<h2>`) of a slide, under which it appears in the slide overview and for screen readers. The `<h1>` belongs to the page the HTML export wraps around the slides (**page title**, `Deck.pageTitle`, ADR 0035).
_Avoid_: Slide name, heading
German UI term: Titel der Folie

**Hidden slide title**:
A slide title with the class `visually-hidden`: not visible on the slide, but present for screen readers, the slide list, the HTML export and the text version. For slides without a visible heading, such as a quote or a large image. It satisfies the rule "Slide title" like any other slide title.
_Avoid_: invisible title, sr-only

**Speaker notes**:
Notes on a slide that only the presenter sees.
_Avoid_: Comments

**Stage direction**:
A short hint in square brackets in the speaker notes, such as `[Pause]`, `[Demo]` or `[Click]`. It appears in the editor and in the presenter view as a colored tag, and as plain text in the export. A Markdown link `[text](address)` is not a stage direction.
_Avoid_: Cue, marker, tag
German UI term: Regieanweisung

**Media item**:
A file, for example an image, that lives in the deck and that slides refer to (`media/<name>`). Media are added, renamed and deleted in the media area on the right; renaming does not update references in slides.
_Avoid_: Asset, attachment, resource
German UI term: Medium (plural: Medien)

**Image HTML**:
The finished `<img>` of a media item with `src` and the media item's text alternative as `alt` (decorative: `alt=""`; without a text alternative `alt` is missing, so the rule "Text alternatives" asks for it), to copy into a slide's HTML.
_Avoid_: Snippet, embed code
German UI term: Bild-HTML

**Active deck**:
The deck in the frontmost Dev Deck window when the agent calls a tool.
_Avoid_: current document
German UI term: Aktives Deck

### Appearance

**Theme**:
The shared appearance of a deck: a complete set of values for the token schema. It is created and edited only in the theme library; a deck picks one.
_Avoid_: Template, layout, design

**Token**:
A named design value of a theme, such as a text, background, syntax or chart color. Internal: slides are styled through classes, not tokens (ADR 0019); the theme editor shows title and description.
_Avoid_: Variable, style value

**Token schema** (`TokenSchema`):
The set of token names, fixed by the app and not extensible by the user, with their default values, including which foreground tokens sit on which background tokens. Grows with new app versions; if a theme lacks a token, its default value applies.
A token can **inherit** from another: without its own value, the other's value applies (for example `color-border` from `color-text-muted`), so existing themes keep their look when new tokens are added.
_Avoid_: Theme structure

**Default value**:
The value the token schema gives a token, which applies as long as a theme does not set it itself.
_Avoid_: Fallback

**Type scale** (`TypoScale`):
A theme's font sizes from a base size (`--size-base`, slide pixels) and a ratio (`--size-scale`); they give the size steps (ADR 0018). When the base size changes, everything grows with it.
_Avoid_: Font size tokens (individual)
German UI term: Typo-Skala

**Size step** (`SizeStep`):
One step of the type scale in T-shirt sizes: `sm`, `md`, `lg`, `xl`, `2xl`, `3xl`, `4xl`. In slides as the class `size-xl`, internally as the token `--size-xl`. Belongs to no HTML element; the scaffold decides which step text and headings get. Changes only the look, never the structure.
_Avoid_: Heading size, `size-h1` … `size-text`, `s`/`m`/`l`
German UI term: Größenstufe

**Design option** (`DesignOption`, `DesignSchema`):
A choice among a few possibilities with which a theme sets the look of a layout or a building block, such as background, alignment or the style of the numbers. Uses only tokens; no CSS of its own (ADR 0009). If a theme lacks it, its default value applies.
_Avoid_: Master, slide master, layout, style (alone)
German UI term: Gestaltungsoption

**Subtitle**:
A short addition to the slide title, in a group with it: `<hgroup><h2>…</h2><p>…</p></hgroup>`. Every paragraph in the group is a subtitle, before or after the title; it follows from the structure, without a class (ADR 0022, 0072). Semantically a paragraph, not a heading.
_Avoid_: Subheadline, subheading, h2 as subtitle
German UI term: Untertitel

**Kicker**:
A short line above the slide title, such as "Part 2" on a section slide. Semantically a paragraph, not a heading, so it does not break the heading order.
_Avoid_: Overline, subheading, eyebrow
German UI term: Dachzeile

**Protected export**:
An HTML export, a text version or a PDF with a password (ADR 0011). HTML and text version are then each one encrypted HTML file that decrypts in the browser after the password is entered; the PDF has only a password to open, no usage restrictions.
_Avoid_: Password ZIP, locked export
German UI term: Geschützter Export

**Background** (`Background`):
How a slide is backed: in the theme per layout (color, gradient or image) and on the single slide as an exception in the tab "Background" (like the theme, color, gradient or image). A color is a theme color (a reference to the token) or a custom color; the app chooses the text colors automatically and checks the contrast everywhere (ADR 0012). Stored per slide as `<id>.background.json`.
_Avoid_: Slide background (for the theme's background color), background CSS
German UI term: Hintergrund

**Background image**:
A background of the kind image: a decorative media item, edge to edge behind a slide's content, either filling or fitting, on every slide type (ADR 0015). The theme can bring an image per layout (`theme-images/`); a slide set to "As in Theme" shows it, and a slide's own image takes precedence (ADR 0028). The scaffold inserts it as `<img class="background" alt="">`. Contrast is secured by "Soften image" (a veil with an opacity computed for the worst case, a default per area in the theme, overridable per slide) or, on title slide, section and statement, by the title in a box (class `box`); with neither, the app checks the text against the image (rule "Text on image", ADR 0029).
_Avoid_: Wallpaper
German UI term: Hintergrundbild

**Video**:
A media item (MP4, MOV, M4V) inserted as an element in a slide's content, never as a background. With sound it needs captions and a statement about audio description; without sound (`muted`) a description (rule "Videos", ADR 0014).
_Avoid_: Clip, film

**Captions file**:
A WebVTT file (`.vtt`) that gives a video with sound its captions (`<track kind="captions">`). Belongs to its video (`VideoAccessories`) and appears only in its details. Not to be confused with a slide's subtitle.
_Avoid_: Subtitle file, caption file
German UI term: Untertitel-Datei

**Audio description** (`AudioDescription`):
A spoken description of what is visible in the video but not audible (WCAG 1.2.5). The slide states whether it is not needed or is contained in the sound (`data-audio-description`).
German UI term: Audiodeskription

**Poster frame**:
The first frame of a video, which the app creates when the video is added (`poster`). Belongs to its video and appears in the PDF and while the video is not playing.
German UI term: Standbild

**Placeholder image**:
A gray image with an image symbol that the app shows while editing when the theme provides an image for a layout but the slide has not chosen one yet. Never appears in presenting or export.
_Avoid_: Dummy image
German UI term: Platzhalterbild

**Theme library** (`ThemeLibrary`):
The app-wide collection of all of a user's themes, edited in Settings. It always contains the fixed themes "Light" and "Dark" (ADR 0025) as well as "Use Case", "Terminal", "Studio", "Soft" and "Signal" (ADR 0075, 0079); they can be duplicated but not changed.
_Avoid_: Theme gallery
German UI term: Theme-Bibliothek

**Theme copy**:
The unchanged version of a library theme that a deck carries in itself (`theme.json`), with its origin (which theme, which version). Makes the deck usable without the library.
_Avoid_: local theme, deck theme
German UI term: Theme-Kopie

**Theme update**:
The explicit replacement of a deck's theme copy with the newer version from the library.
_Avoid_: Sync

### Developer content

**Code block** (`CodeBlock`):
Source code on a slide, as text with syntax highlighting in theme colors.
_Avoid_: Snippet, code image
German UI term: Code-Block

**Code highlighting** (`CodeSteps`):
Highlighting certain lines of a code block step by step during the talk (`data-steps`). Lines that are not highlighted keep their full contrast.
_Avoid_: Line highlighting, code animation
German UI term: Code-Hervorhebung

**Step**:
One state of the code highlighting: the lines of a code block that are highlighted together. The steps of a slide follow one another across all its code blocks.
_Avoid_: Fragment, build
German UI term: Schritt

**Step error** (`StepError`):
A step specification that cannot be read or points to a line the code block does not have. Not a finding, but blocks agent changes (JSON key `step_error`).
_Avoid_: Error (alone)
German UI term: Schrittfehler

**Element** (`SlidesElement`, `Insert`):
A piece of HTML that you insert at the cursor position of a slide via "Insert", such as a list, image, table, code block, box or columns, with accessible markup and placeholders. After insertion it is ordinary HTML. Unlike a layout it does not fill a whole slide.
_Avoid_: Snippet, component

**Highlight**:
A spot or an entry that `<mark>` highlights: in text as a marking, directly in an entry of a building block as a highlighted box. Screen readers announce it (ADR 0024).
_Avoid_: Accent (as a class), highlight class
German UI term: Hervorhebung

**Building block** (`BuildingBlocks`):
A predefined graphical presentation of a list or a section, selected by class: flow (`flow-horizontal`, `flow-vertical`, boxes with arrows), group (`group-horizontal`, `group-vertical`, boxes without arrows), hierarchy (`hierarchy`, tree), cycle (`cycle`), pyramid (`pyramid`, levels), matrix (`matrix`, 2×2 table), comparison (`comparison`, table) or box (`box`); `<mark>` directly in an entry highlights it (ADR 0024, 0041). The content remains text and is therefore accessible without a text alternative. Whether `ol` or `ul` says whether the order matters; the look is determined by the class alone.
_Avoid_: SmartArt, shape
German UI term: Baustein

**Chart** (`Charts`):
A bar or donut chart, written as a table with `<caption>` and header cells and a class (`chart-bar`, `chart-bar-horizontal`, `chart-bar-stacked`, `chart-donut`). The scaffold draws the SVG from it in theme colors and leaves the table for screen readers (ADR 0042). A donut shows a total in the middle if the table has a `<tfoot>` row (ADR 0056).
_Avoid_: Graphic, image
German UI term: Diagramm

**Layout** (`SlideLayout`):
The scaffold of a whole new slide, slide type and content with placeholder text, from which every new slide arises, in the order of the gallery: title slide, agenda, section, statement, full screen (ADR 0027) and blank, only title and subtitle (ADR 0037, 0049). Every new slide has title and subtitle where the layout provides one. After insertion the content is ordinary HTML; a layout is never applied to an existing slide, but the slide type can be switched.
_Avoid_: Template, master, slide master
German UI term: Vorlage

**Full screen**:
A framed slide (slide type `fullscreen`) with an image that fills the whole slide (`<figure>` without a class; the scaffold marks it, ADR 0050). The image is content with a text alternative, the title only for screen readers; a caption goes in the box (ADR 0027).
_Avoid_: Background image (that is always decoration), full bleed
German UI term: Vollbild

**Slide type** (`SlideType`):
A property of a slide: free (internally `standard`), title slide (`titleSlide`), agenda, section, statement or full screen (ADR 0016, 0047). Determines how the scaffold wraps the content and which design of the theme applies; it is not in the HTML. Can be switched without changing the HTML (agent tool `slide_type_set`).
_Avoid_: Slide kind, layout, master
German UI term: Folienart

**Framed slide**:
A slide of the slide type title slide, agenda, section, statement or full screen. Its layout (alignment, vertical position, size, numbers) is set by the theme alone; layout classes in the HTML have no effect there (ADR 0047).
_Avoid_: Fixed slide type
German UI term: Gerahmte Folie

**Free slide**:
A slide of the slide type free. There the HTML decides the arrangement with classes (`columns`, `push-…`); the theme supplies only tokens (ADR 0047).
_Avoid_: Default slide, blank slide
German UI term: Freie Folie

**Agenda**:
A framed slide: `<h2>Agenda</h2>` and an ordinary list in which each item has a main text and optionally a sub line (`<li>Main text<p>Sub line</p></li>`). The layout creates every item with a sub line so you find it; you delete it where you do not need it. If no item has a sub line, the main text gets larger. The theme chooses direction (vertical or horizontal), for horizontal the structure (number left or above) and width (by content or equal), counting style, a free number format with `{n}`, size, color and font of the number, and a background of color or gradient (ADR 0047, 0053).
_Avoid_: Table of contents

**Columns**:
Content side by side: `columns` in equally wide columns (wraps when there are many elements), `columns-2-1` and `columns-1-2` with fixed proportions, each digit one column (ADR 0024). Directly under the title they fill the height.
_Avoid_: Grid, split, tiles
German UI term: Spalten

**Callout** (`CalloutVariant`, `CalloutStyle`):
A tinted box for info, success, warning or error (`<div class="callout-warning">`): surface and stripe or border in the variant's color, text in the text color. The app puts a symbol in front that names the variant for screen readers too (ADR 0026); the text itself carries no label. Not to be confused with a **notice**, the level of a finding.
_Avoid_: Alert, admonition, accent box
German UI term: Hinweis (Info, Erfolg, Warnung, Fehler)

**Text alternative** (`TextAlternative`):
The verbal equivalent of an image: a short description in the alt attribute. A media item can bring a text alternative as a default; it goes into `alt` through the image HTML and is independent afterwards, so later changes to the media item change no slide.
_Avoid_: Alt text (only for the short description of an image), caption
German UI term: Textalternative

### Accessibility

**Rule set** (`Rules`, `RuleCatalog`, `Rule`):
The rules every slide is checked against: the automatically checkable part of WCAG 2.1 AA (EN 301 549), equally for manual and agent changes. The rules have titles and a stable identifier (`RuleID`), no numbers, and are grouped by topic (`RuleGroup`, ADR 0034). Each has a **check type** (`CheckType`): automatic, partial or to be checked by yourself. Separate from them are **writing aids** (`AgentWritingAids`): guidance for the agent only, without a finding.
_Avoid_: Linter, checklist
German UI term: Regelwerk (the rules page: Regeln)

**Finding** (`Finding`):
A concrete violation of a rule of the rule set by a slide or by the deck as a whole. It has a level (`Finding.Step`): **Violation** (`violation`; proven, blocks the agent and warns before presenting and export) or **Notice** (`to_check` in the agent's JSON, `toCheck` in code; the app cannot judge it reliably, the user decides; neither block nor warning), ADR 0031, 0039. Not to be confused with the notice bar in the theme or with a callout.
_Avoid_: Error, warning, issue (in code)
German UI term: Befund (English UI: Issue); Violation = Verstoß, Notice = Hinweis

**Broken reference** (`ReferenceErrors`):
A reference in a slide to a media item that does not exist in the deck. Not a finding, because it breaks no rule of the rule set, but it blocks agent changes likewise (JSON key `reference_errors`).
_Avoid_: Broken link
German UI term: Verweisfehler

### AI support

**Agent**:
Claude in Claude Desktop or Claude Code, which reads and changes the active deck through Dev Deck's tools (`AgentTools`) and cannot apply a change that has a finding.
_Avoid_: Bot, copilot, AI

**Chat**:
A conversation with the agent in Claude Desktop or Claude Code. Belongs to no deck and does not live in Dev Deck.
_Avoid_: Session, conversation

**Agent task**:
A chat message together with all the changes the agent then makes to exactly one deck; every change is applied immediately while the deck stays editable.
_Avoid_: Prompt, request
German UI term: Agent-Auftrag

**Write conflict**:
An attempt by the agent to write to a slide that has changed since it last read it, or to a text passage that no longer exists. It is rejected; the agent reads again and retries (JSON key `write_conflict`).
_Avoid_: Merge conflict, collision
German UI term: Schreibkonflikt

### Presenting and sharing

**Present**:
Showing a deck full screen within the app.
_Avoid_: Play, slideshow
German UI term: Präsentieren

**Presenter view**:
The presenter's view with current and next slide, speaker notes, time and position; with two screens on their own, otherwise switchable.
German UI term: Presenter-Ansicht

**Remote control** (`RemoteControl`):
A compact page on the local network with which an iPhone or another device moves forward and back while presenting, ends the talk after a short countdown and shows position and time (ADR 0020, 0064). The QR code only opens the page; only someone who enters the remote's PIN may control. The app generates the PIN.
_Avoid_: Remote, clicker
German UI term: Fernbedienung

**Audience view**:
The current slide full screen for the audience, in the current step of the code highlighting.
_Avoid_: Projector view, slideshow
German UI term: Publikumsansicht

**HTML export** (`HTMLExport`):
The accessible version of a deck that plays in the browser, with all theme values.
_Avoid_: Web export, source export

**Visual export** (`VisualExport`):
An export as PDF, explicitly not accessible and by default together with a text version.
_Avoid_: Print version, PNG export
German UI term: Visueller Export

**Text version** (`TextVersion`):
The accessible companion text to a visual export: a single HTML file without styling with all slide titles, contents and text alternatives in reading order; images appear in it as their text alternative. It contains speaker notes exactly when they are also in the PDF.
_Avoid_: Transcript, handout
German UI term: Textfassung

## German UI terms

The app's user interface is English in the source and translated into German (ADR 0080). The German words below appear only in the German translation (`Core/Sources/Resources/de.lproj`, `App/Localizable.xcstrings`). Code, docs and prompts use the English term.

| English (canonical) | German UI term |
|---|---|
| Deck | Deck |
| Slide | Folie |
| Slide title | Folientitel / Titel der Folie |
| Hidden slide title | Unsichtbarer Folientitel |
| Speaker notes | Speaker Notes / Notizen |
| Stage direction | Regieanweisung |
| Media item / Media | Medium / Medien |
| Text alternative | Textalternative |
| Theme, Token | Theme, Token |
| Theme library | Theme-Bibliothek |
| Theme copy | Theme-Kopie |
| Type scale | Typo-Skala |
| Size step | Größenstufe |
| Design option | Gestaltungsoption |
| Layout | Vorlage |
| Slide type | Folienart |
| Framed slide | Gerahmte Folie |
| Free slide | Freie Folie |
| Full screen | Vollbild |
| Columns | Spalten |
| Subtitle | Untertitel |
| Kicker | Dachzeile |
| Background, Background image | Hintergrund, Hintergrundbild |
| Placeholder image | Platzhalterbild |
| Element | Element |
| Callout (Info, Success, Warning, Error) | Hinweis (Info, Erfolg, Warnung, Fehler) |
| Building block | Baustein |
| Chart | Diagramm |
| Highlight (`<mark>`) | Hervorhebung |
| Code block, Code highlighting, Step | Code-Block, Code-Hervorhebung, Schritt |
| Video, Captions file, Audio description, Poster frame | Video, Untertitel-Datei, Audiodeskription, Standbild |
| Rule set / Rules | Regelwerk / Regeln |
| Finding (UI: Issue), Violation, Notice | Befund, Verstoß, Hinweis |
| Broken reference | Verweisfehler |
| Step error | Schrittfehler |
| Agent, Agent task | Agent, Agent-Auftrag |
| Write conflict | Schreibkonflikt |
| Present | Präsentieren |
| Presenter view, Audience view | Presenter-Ansicht, Publikumsansicht |
| Remote control, Remote PIN | Fernbedienung, PIN der Fernbedienung |
| HTML export, Visual export | HTML-Export, Visueller Export |
| Text version | Textfassung |
