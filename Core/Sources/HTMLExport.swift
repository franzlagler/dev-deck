import Foundation

/// HTML export: a folder that runs offline in the browser and is the accessible version of the deck.
/// On opening, reading mode (all slides with notes one below the other), switchable to presentation mode.
/// Without JavaScript, reading mode remains fully usable.
public enum HTMLExport {
    /// Files of the export by relative path.
    /// - Parameter autor: appears as `<meta name="author">`, empty is omitted.
    public static func files(`for` deck: Deck, author: String = "") -> [String: Data] {
        var files: [String: Data] = [
            "index.html": Data(index(deck, author: author).utf8),
            "style.css": Data((style(deck.theme) + "\n" + Design.slidesCss(for: deck) + "\n" + Background.css(for: deck)).utf8),
            "controls.js": Data(controls(DeckTexts(language: deck.language)).utf8),
        ]
        files.merge(Fonts.all) { _, new in new }
        for (name, data) in deck.media {
            files[Deck.reference(onMedium: name)] = data
        }
        for (option, data) in deck.theme.images {
            files[Deck.reference(onThemeImage: option)] = data
        }
        return files
    }

    // MARK: index.html

    static func index(_ deck: Deck, author: String = "") -> String {
        let texts = DeckTexts(language: deck.language)
        let title = deck.pageHeading
        let count = deck.slides.count
        let slides = deck.slides.enumerated().map { index, slide -> String in
            let number = index + 1
            let label = texts.slideOf(number, count) + (slide.slideTitle.map { ": \($0)" } ?? "")
            let steps = CodeSteps.steps(in: slide)
            let stepData = steps.isEmpty ? "" :
                #" data-step-lines="[\#(steps.map { "[\($0.block),[\($0.lines.map(String.init).joined(separator: ","))]]" }.joined(separator: ","))]""#
                + #" data-step-announcements="\#(SlidesScaffold.masked(steps.map { CodeSteps.description($0.lines, language: deck.language) }.joined(separator: "|")))""#
            let content = SlidesScaffold.content(for: slide, step: nil, language: deck.language, theme: deck.theme)
            let notes = NotesHTML.html(slide.notes)
            var block = #"<section class="slide" id="slide-\#(number)">"#
            block += #"<div class="stage"><section aria-roledescription="\#(texts.slide)" aria-label="\#(SlidesScaffold.masked(label))"\#(Background.attribute(for: slide, number: number, in: deck))\#(Background.formatAttribute(for: slide, number: number))\#(stepData)>"#
            block += "\n\(content)\n</section></div>"
            if !notes.isEmpty {
                block += #"<aside class="notes" aria-label="\#(texts.notesToSlide(number))">\#(notes)</aside>"#
            }
            return block + "</section>"
        }.joined(separator: "\n")

        return """
        <!doctype html>
        <html lang="\(SlidesScaffold.masked(deck.language))">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">\(authorMeta(author))
        <title>\(CodeBlock.masked(title))</title>
        <link rel="stylesheet" href="style.css">
        </head>
        <body class="reading-mode no-js">
        <nav class="controls" aria-label="\(texts.presentation)" hidden>
        <button type="button" data-action="back">\(texts.back)</button>
        <button type="button" data-action="next">\(texts.next)</button>
        <span class="position" aria-hidden="true"></span>
        <button type="button" data-action="notes" aria-pressed="false" hidden>\(texts.notes)</button>
        <button type="button" data-action="mode">\(texts.talkStart)</button>
        </nav>
        <main>
        <h1>\(CodeBlock.masked(title))</h1>
        \(slides)
        </main>
        <div id="announcement" class="visually-hidden" aria-live="polite"></div>
        <script src="controls.js"></script>
        </body>
        </html>
        """
    }

    /// `<meta name="author">` on its own line, or nothing.
    static func authorMeta(_ author: String) -> String {
        let name = author.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "" : "\n" + #"<meta name="author" content="\#(SlidesScaffold.masked(name))">"#
    }

    // MARK: style.css

    static func style(_ theme: Theme) -> String {
        theme.css + "\n" + SlidesScaffold.slidesStyle + "\n" + Design.css(for: theme) + "\n" + exportStyle
    }

    static let exportStyle = #"""
    /* Export: page, control, reading and presentation mode */
    html, body { margin: 0; background: var(--color-background); color: var(--color-text); font-family: var(--font-body); }
    .controls { position: sticky; top: 0; z-index: 10; display: flex; flex-wrap: wrap; gap: 12px; align-items: center;
      padding: 12px 16px; background: var(--color-surface); border-bottom: 2px solid var(--color-text-muted); font-size: 18px; }
    .controls button { font: inherit; padding: 8px 16px; border-radius: var(--radius-small); cursor: pointer;
      border: 2px solid var(--color-text-muted); background: var(--color-background); color: var(--color-text); }
    .controls button:focus-visible, .slide:focus-visible { outline: 4px solid var(--color-accent); outline-offset: 2px; }
    .controls .position { margin-left: auto; font-variant-numeric: tabular-nums; }
    /* Reduced motion (ADR 0040): whoever sets the system this way gets no animation and no transition in the export. */
    @media (prefers-reduced-motion: reduce) {
      *, *::before, *::after { animation-duration: 0.01ms !important; animation-iteration-count: 1 !important;
        transition-duration: 0.01ms !important; scroll-behavior: auto !important; }
    }
    .stage { overflow: hidden; }
    .stage > section { zoom: var(--zoom, 0.62); }

    /* Reading mode: all slides one below the other, notes below them */
    .reading-mode main { max-width: 1240px; margin: 0 auto; padding: 24px 16px 64px; display: grid; gap: 48px;
      grid-template-columns: minmax(0, 1fr); } /* Slides may become narrower than their content, otherwise the zoom has no effect */
    /* The <h1> of the page (ADR 0035): visible in reading mode, during the talk only for screen readers. */
    .reading-mode main > h1 { margin: 0; font-family: var(--font-heading); color: var(--color-heading); font-size: 48px; line-height: 1.2; }
    .presenting-mode main > h1 { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); white-space: nowrap; }
    .reading-mode .stage { border: 2px solid var(--color-surface); border-radius: var(--radius); }
    .reading-mode .notes { font-size: 20px; line-height: 1.5; margin-top: 12px; padding: 12px 16px;
      border-left: 6px solid var(--color-accent); background: var(--color-surface); }
    .notes > :first-child { margin-top: 0; } .notes > :last-child { margin-bottom: 0; }

    /* Without JavaScript: scale slides down in steps according to the window width */
    @media (max-width: 1300px) { .no-js .stage > section { zoom: 0.6; } }
    @media (max-width: 1000px) { .no-js .stage > section { zoom: 0.48; } }
    @media (max-width: 760px) { .no-js .stage > section { zoom: 0.36; } }
    @media (max-width: 520px) { .no-js .stage > section { zoom: 0.24; } }

    /* Presentation mode: one slide, centered on black */
    :root:has(.presenting-mode), .presenting-mode { background: #000; }
    .slide { scroll-margin-top: 80px; }
    .presenting-mode main { position: fixed; inset: 0; display: flex; align-items: center; justify-content: center; }
    .presenting-mode .slide:not(.active) { display: none; }
    .presenting-mode .notes { display: none; }
    .presenting-mode.notes-visible .slide.active .notes { display: block; position: fixed; left: 0; right: 0; bottom: 64px;
      max-height: 30vh; overflow: auto; font-size: 22px; line-height: 1.5; padding: 16px 24px; background: var(--color-surface); color: var(--color-text); }
    .presenting-mode .controls { position: fixed; top: auto; bottom: 0; left: 0; right: 0; opacity: 0; }
    .presenting-mode .controls:hover, .presenting-mode .controls:focus-within { opacity: 1; }
    """#

    // MARK: controls.js

    /// Controls with the texts in the language of the deck.
    static func controls(_ texts: DeckTexts) -> String {
        let replacements = [("__READING_MODE__", texts.readingMode), ("__START_TALK__", texts.talkStart),
                           ("__PRESENTATION_MODE__", texts.presentationMode), ("__NOTES_SHOWN__", texts.notesShown),
                           ("__NOTES_HIDDEN__", texts.notesHidden), ("__STEP__", texts.step), ("__OF__", texts.of)]
        return replacements.reduce(controlLayout) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }

    private static let controlLayout = #"""
    // Dev Deck – control of the HTML export. Without JavaScript all slides stay readable one below the other.
    (() => {
      "use strict";
      const body = document.body;
      body.classList.remove("no-js");
      const nav = document.querySelector(".controls");
      nav.hidden = false;
      const button = (action) => nav.querySelector(`[data-action="${action}"]`);
      const blocks = [...document.querySelectorAll(".slide")];
      const announcement = document.getElementById("announcement");
      const position = nav.querySelector(".position");
      let slide = 0, step = 0, jump = "";

      const presenting = () => body.classList.contains("presenting-mode");
      const sectionOf = (i) => blocks[i].querySelector("section");
      const steps = (i) => JSON.parse(sectionOf(i).dataset.stepLines || "[]");
      const title = (i) => sectionOf(i).getAttribute("aria-label");
      const stepAnnouncement = (i, s) => (sectionOf(i).dataset.stepAnnouncements || "").split("|")[s - 1] || "";

      function say(text) {
        announcement.textContent = "";
        requestAnimationFrame(() => { announcement.textContent = text; });
      }

      function zoom() {
        for (const block of blocks) {
          const factor = presenting()
            ? Math.min(innerWidth / 1920, innerHeight / 1080)
            : block.querySelector(".stage").clientWidth / 1920;
          block.querySelector("section").style.setProperty("--zoom", factor);
        }
      }

      function highlight() {
        for (const line of document.querySelectorAll(".line.highlighted")) line.classList.remove("highlighted");
        if (!presenting() || step === 0) return;
        const [block, lineNumbers] = steps(slide)[step - 1];
        const code = sectionOf(slide).querySelectorAll("code")[block];
        const all = code ? code.querySelectorAll(".line") : [];
        for (const lineNumber of lineNumbers) all[lineNumber - 1]?.classList.add("highlighted");
      }

      function show(newSlide, newStep, announce = true) {
        if (newSlide !== slide) for (const v of document.querySelectorAll("video")) v.pause();
        slide = Math.max(0, Math.min(newSlide, blocks.length - 1));
        step = newStep;
        blocks.forEach((block, i) => {
          block.classList.toggle("active", i === slide);
          block.hidden = presenting() && i !== slide;
        });
        highlight();
        position.textContent = `${slide + 1} / ${blocks.length}`;
        history.replaceState(null, "", `#slide-${slide + 1}`);
        if (!presenting() && announce) blocks[slide].scrollIntoView({ block: "start" });
        if (announce) say(step > 0 ? `__STEP__ ${step} __OF__ ${steps(slide).length}: ${stepAnnouncement(slide, step)}` : title(slide));
      }

      function next() {
        if (presenting() && step < steps(slide).length) show(slide, step + 1);
        else if (slide < blocks.length - 1) show(slide + 1, 0);
      }

      function back() {
        if (presenting() && step > 0) show(slide, step - 1);
        else if (slide > 0) show(slide - 1, presenting() ? steps(slide - 1).length : 0);
      }

      function setMode(newPresenting) {
        body.classList.toggle("presenting-mode", newPresenting);
        body.classList.toggle("reading-mode", !newPresenting);
        button("mode").textContent = newPresenting ? "__READING_MODE__" : "__START_TALK__";
        button("notes").hidden = !newPresenting;
        zoom();
        show(slide, 0, false);
        if (!newPresenting) blocks[slide].scrollIntoView({ block: "start" });
        say(newPresenting ? `__PRESENTATION_MODE__. ${title(slide)}` : "__READING_MODE__");
        if (newPresenting && document.documentElement.requestFullscreen) document.documentElement.requestFullscreen().catch(() => {});
        if (!newPresenting && document.fullscreenElement) document.exitFullscreen().catch(() => {});
      }

      function toggleNotes() {
        const visible = body.classList.toggle("notes-visible");
        button("notes").setAttribute("aria-pressed", String(visible));
        say(visible ? "__NOTES_SHOWN__" : "__NOTES_HIDDEN__");
      }

      nav.addEventListener("click", (event) => {
        const action = event.target.closest("button")?.dataset.action;
        if (action === "next") next();
        else if (action === "back") back();
        else if (action === "mode") setMode(!presenting());
        else if (action === "notes") toggleNotes();
      });

      // Start or pause the video of the current slide (key V, ADR 0014).
      function video() {
        const v = sectionOf(slide).querySelector("video");
        if (v) { if (v.paused) v.play(); else v.pause(); }
      }

      document.addEventListener("keydown", (event) => {
        if (event.altKey || event.ctrlKey || event.metaKey) return;
        // In the controls of a video the keys belong to the video.
        if (event.target.closest?.("video")) return;
        if (!presenting()) {
          if (event.key === "f" || event.key === "F") { setMode(true); event.preventDefault(); }
          return;
        }
        const key = event.key;
        if (["ArrowRight", "PageDown", " "].includes(key)) next();
        else if (["ArrowLeft", "PageUp"].includes(key)) back();
        else if (key === "Home") show(0, 0);
        else if (key === "End") show(blocks.length - 1, 0);
        else if (key === "Escape") setMode(false);
        else if (key === "n" || key === "N") toggleNotes();
        else if (key === "v" || key === "V") video();
        else if (/^[0-9]$/.test(key)) { jump += key; return; }
        else if (key === "Enter" && jump) { show(Number(jump) - 1, 0); jump = ""; }
        else return;
        event.preventDefault();
      });

      addEventListener("resize", zoom);
      const start = /^#slide-(\d+)$/.exec(location.hash);
      slide = start ? Number(start[1]) - 1 : 0;
      zoom();
      show(slide, 0, false);
    })();
    """#
}

extension Deck {
    /// The `<h1>` of the page in the HTML export: the chosen page title, otherwise the title of the first slide (ADR 0035).
    public var pageHeading: String {
        let own = pageTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        return own.isEmpty ? (slides.first?.slideTitle ?? DeckTexts(language: language).presentation) : own
    }
}
