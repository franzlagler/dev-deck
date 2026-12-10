import CoreGraphics

/// Generates the document scaffold around a slide fragment.
/// Only the app generates this scaffold (see ADR 0001), so that language and slide semantics are always correct.
public enum FolienGeruest {
    /// Logical slide size in CSS pixels.
    public static let breite = 1920
    public static let hoehe = 1080

    /// Zoom factor with which the rendering fits the slide completely into `flaeche`.
    /// The scaffold does not scale itself; the rendering (e.g. WKWebView `pageZoom`) does.
    public static func zoom(fuer flaeche: CGSize) -> CGFloat {
        let faktor = min(flaeche.width / CGFloat(breite), flaeche.height / CGFloat(hoehe))
        return max(faktor, 0.01)
    }

    /// - Parameter schritt: Step of the code highlighting (starting at 1); `nil` shows no highlighting.
    /// - Parameter platzhalter: when editing, show a placeholder image where the Theme provides an image,
    ///   but the slide has none yet; never in presentation or export.
    public static func dokument(fuer slide: Slide, in deck: Deck, schritt: Int? = nil, platzhalter: Bool = false) -> String {
        let nummer = (deck.slides.firstIndex(of: slide) ?? 0) + 1
        let texte = Decktexte(sprache: deck.sprache)
        var label = texte.folieVon(nummer, deck.slides.count)
        if let titel = slide.folientitel {
            label += ": \(titel)"
        }
        return """
        <!doctype html>
        <html lang="\(maskiert(deck.sprache))">
        <head>
        <meta charset="utf-8">
        <style>
        \(deck.theme.css)
          html, body { margin: 0; overflow: hidden; background: var(--color-background); }
          /* The preview is re-zoomed at every step while the window size is dragged: without pixel alignment of the text the letters would jump. */
          html { text-rendering: geometricPrecision; }
        \(folienStil)
        \(Gestaltung.css(fuer: deck.theme.fuer(slide)))
        \(Hintergrund.css(fuer: slide, nummer: nummer, in: deck))
        </style>
        </head>
        <body>
        <main>
        <section aria-roledescription="\(texte.folie)" aria-label="\(maskiert(label))"\(Hintergrund.attribut(fuer: slide, nummer: nummer, in: deck))>
        \(inhalt(fuer: slide, schritt: schritt, sprache: deck.sprache, theme: deck.theme, platzhalter: platzhalter))
        </section>
        </main>
        </body>
        </html>
        """
    }

    /// Content of the `<section>`: the background image (if set) right at the front, then the processed HTML.
    /// - Parameter sprache: Language of the deck, e.g. for the label on the callout symbol.
    /// - Parameter theme: Theme of the deck; without its own background, the slide shows its image (ADR 0028).
    /// - Parameter platzhalter: When editing, a placeholder where the Theme provides an image but has none.
    public static func inhalt(fuer slide: Slide, schritt: Int?, sprache: String, theme: Theme? = nil, platzhalter: Bool = false) -> String {
        // Agenda and Vollbild are Folienarten: the scaffold marks the list or the figure; the HTML has no class for this.
        func markiert(_ tag: String, _ klasse: String) -> String {
            slide.html.replacingOccurrences(of: "<\(tag)>", with: "<\(tag) class=\"\(klasse)\">", options: [], range: slide.html.range(of: "<\(tag)>"))
        }
        let quelle = switch slide.wirksameFolienart {
        case .agenda: markiert("ol", "agenda")
        case .vollbild: markiert("figure", "fullscreen")
        default: slide.html
        }
        var html = CodeBlock.hebeHervor(in: Bausteine.bereite(quelle, sprache: sprache, radius: theme.map(Self.radius(in:)) ?? 12, donutLuecke: theme.map(Self.donutLuecke(in:)) ?? 8), schritt: schritt)
        // The Folienart wraps the content; it does not appear in the slide's HTML (ADR 0016).
        if let klasse = slide.folienart.klasse { html = "<div class=\"\(klasse)\">\n\(html)\n</div>" }
        if let bild = slide.hintergrund?.bildHTML { return bild + "\n" + html }
        if slide.hintergrund == nil, let theme, let option = theme.themeBild(fuer: slide) {
            return #"<img class="background" src="\#(Deck.verweis(aufThemeBild: option))" alt="">"# + "\n" + html
        }
        if slide.hintergrund == nil, platzhalter, let theme, theme.siehtBildVor(fuer: slide) { return Hintergrund.platzhalterHTML + "\n" + html }
        return html
    }

    /// Radius of the boxes in the Theme in pixels; charts round their bars with it.
    static func radius(in theme: Theme) -> Double {
        Double(theme.wert("radius").filter { $0.isNumber || $0 == "." }) ?? 12
    }

    /// Gap between donut segments: the border (lies half on each side) needs room,
    /// plus some remaining air.
    static func donutLuecke(in theme: Theme) -> Double {
        func px(_ name: String) -> Double { Double(theme.wert(name).filter { $0.isNumber || $0 == "." }) ?? 0 }
        return px("border-width") + 8
    }

    /// Styling of a slide from Theme tokens – shared by preview, presentation and HTML export.
    public static var folienStil: String {
        """
          \(Schriften.fontFace)
          section[aria-roledescription] {
            width: \(breite)px; height: \(hoehe)px; box-sizing: border-box; padding: var(--space-slide);
            background: var(--color-background); color: var(--color-text);
            font-family: var(--font-body); font-size: var(--size-md); line-height: var(--line-height-text);
            overflow: hidden;
          }
          h1, h2, h3, h4, h5, h6 { font-family: var(--font-heading); color: var(--color-heading); font-weight: var(--font-weight-heading); letter-spacing: var(--letter-spacing-heading); line-height: var(--line-height-heading); margin: 0 0 var(--space-block); }
          /* Size steps (ADR 0018): which step an element gets is decided by the scaffold, not the Theme. */
          h2 { font-size: var(--size-2xl); }
          h3 { font-size: var(--size-xl); }
          h4 { font-size: var(--size-lg); }
          p, ul, ol, table, pre, figure, blockquote { margin: 0 0 var(--space-block); }
          /* Columns: columns equal width (wraps), columns-2-1 and columns-1-2 with fixed proportions – each digit is one column (ADR 0024). */
          :is(.columns, .columns-2-1, .columns-1-2) { display: grid; gap: var(--space-gap); }
          .columns { grid-template-columns: repeat(auto-fit, minmax(min(320px, 100%), 1fr)); }
          .columns-2-1 { grid-template-columns: 2fr 1fr; }
          .columns-1-2 { grid-template-columns: 1fr 2fr; }
          :is(.columns, .columns-2-1, .columns-1-2) > * { min-width: 0; }
          :is(.columns, .columns-2-1, .columns-1-2) > * > :last-child { margin-bottom: 0; }
          /* push-bottom: pushes the element and everything after it to the bottom edge of its area – visual only,
             the reading order stays. */
          :is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *):has(> .push-bottom) { display: flex; flex-direction: column; }
          .push-bottom { margin-top: auto; }
          /* push-middle: places the element in the vertical middle of the space below the title – visual only. */
          :is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *):has(> .push-middle) { display: flex; flex-direction: column; }
          .push-middle { margin-block: auto; }
          /* push-right: the element becomes as wide as its content and moves to the right edge. */
          .push-right { display: block; width: fit-content; max-width: 100%; margin-left: auto; }
          .push-left { display: block; width: fit-content; max-width: 100%; margin-right: auto; }
          .push-center { display: block; width: fit-content; max-width: 100%; margin-left: auto; margin-right: auto; }
          a { color: var(--color-link); }
          code, pre, kbd, samp { font-family: var(--font-code); }
          pre { background: var(--color-code-background); color: var(--color-code-text); border: var(--code-border-width) solid var(--color-code-border); padding: 0.6em 0.8em; border-radius: var(--radius); white-space: pre-wrap; overflow-wrap: anywhere; box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-code-border); }
          :not(pre) > code { background: var(--color-surface); padding: 0.05em 0.3em; border-radius: var(--radius-small); }
          pre, :not(pre) > code { font-size: max(24px, calc(1em * var(--size-code))); }
          table { border-collapse: separate; border-spacing: 0; width: 100%; }
          /* No overflow: hidden on the table: it would also cut off the caption at the rounded corner. The corners of the cells are rounded individually below. */
          /* Caption of tables (also Matrix and Vergleich): left, movable with push-left/-center/-right, at the end of the table below it. */
          /* Same side spacing as the cells (0.6 em of the text size) so that caption and row text line up. */
          /* One caption for all: small, bold, heading color – like the title of the charts (.chart .titel). */
          caption { text-align: left; padding: 0 calc(var(--size-md) * 0.6) 0.4em; font-size: var(--size-sm); font-weight: 700; color: var(--color-heading); }
          caption:last-child, caption.push-bottom { caption-side: bottom; padding: 0.4em calc(var(--size-md) * 0.6) 0; margin: 0; }
          caption.push-left { display: table-caption; width: auto; margin: 0; text-align: left; }
          caption.push-center { display: table-caption; width: auto; margin: 0; text-align: center; }
          caption.push-right { display: table-caption; width: auto; margin: 0; text-align: right; }
          /* Table lines: Gestaltung.css (table-lines-weight). */
          th, td { padding: 0.3em 0.6em; text-align: left; }
          th { font-family: var(--font-heading); font-weight: var(--font-weight-heading); }
          img, svg, video { max-width: 100%; }
          /* Description list: term bold, explanation indented like list text. */
          dt { font-weight: 700; margin: 0; }
          dd { margin: 0 0 calc(var(--space-block) / 2); padding-left: 1.1em; }
          dl > :last-child { margin-bottom: 0; }
          .muted { color: var(--color-text-muted); }
          /* For screen readers only: e.g. a Folientitel that should not be visible. */
          .visually-hidden { position: absolute; width: 1px; height: 1px; padding: 0; margin: -1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; border: 0; }
          /* Bausteine: boxes following the list principle; ol and ul look the same. */
          :is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical), .hierarchy, .hierarchy ul, .hierarchy ol { list-style: none; margin: 0 0 var(--space-block); padding: 0; }
          :is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical) > li, .hierarchy .node, .box {
            background: var(--color-surface); color: var(--color-text); border: var(--border-width) solid var(--color-box-border);
            border-radius: var(--radius); padding: var(--space-box-y) var(--space-box-x); box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-box-border);
          }
          /* Highlighting with <mark> (ADR 0024): a spot in the text; if mark wraps the whole text of an entry,
             it marks Bausteine: prepare it with data-highlight, and the whole box takes the accent color. */
          mark { background: var(--color-accent); color: var(--color-on-accent); padding: 0.1em 0.35em; border-radius: var(--radius-small); -webkit-box-decoration-break: clone; box-decoration-break: clone; }
          :is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical) > li[data-highlight], .hierarchy li[data-highlight] > .node {
            background: var(--color-accent); color: var(--color-on-accent); border-color: var(--color-accent);
          }
          :is(:is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical) > li[data-highlight], .hierarchy li[data-highlight] > .node) mark { background: none; color: inherit; padding: 0; }
          :is(:is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical) > li[data-highlight], .hierarchy li[data-highlight] > .node, mark) :is(a, code) { color: inherit; }
          :is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical) > li > :last-child, .box > :last-child { margin-bottom: 0; }
          :is(.flow-horizontal, .flow-vertical) { display: flex; align-items: stretch; gap: var(--space-gap); }
          :is(.flow-horizontal, .flow-vertical) > li { flex: 1; position: relative; align-content: center; text-align: center; }
          /* Arrows between the boxes: a block arrow, traced after the bold system arrow (shaft 0.119 em, tip 0.62 em wide), as
             a shape with clip-path. The same arrow applies to flow, cycle and the cycle's return path. It is not tied to the line weight of the Theme,
             has no text (screen readers hear nothing) and sits centered in the gap. */
          :is(.flow-horizontal, .flow-vertical, .cycle) { --strich: 0.12em; --halb: 0.31em; --abstand: calc(var(--space-gap) * 0.15); }
          :is(.flow-horizontal, .flow-vertical) > li + li::before, .cycle > li + li::before { content: ""; position: absolute; background: var(--color-border); }
          /* left and top count from the inner edge of the box: the gap starts at the outer edge, so the border is added. */
          :is(.flow-horizontal, .cycle) > li + li::before {
            left: calc(-1 * var(--space-gap) - var(--border-width) + var(--abstand)); width: calc(var(--space-gap) - 2 * var(--abstand));
            top: 50%; height: calc(2 * var(--halb)); margin-top: calc(-1 * var(--halb));
            clip-path: polygon(0 calc(var(--halb) - var(--strich) / 2), calc(100% - calc(var(--strich) * 1.4142) - var(--strich) / 2) calc(var(--halb) - var(--strich) / 2), calc(100% - calc(var(--strich) * 1.4142) - var(--halb)) 0, calc(100% - var(--halb)) 0, 100% var(--halb), calc(100% - var(--halb)) calc(2 * var(--halb)), calc(100% - calc(var(--strich) * 1.4142) - var(--halb)) calc(2 * var(--halb)), calc(100% - calc(var(--strich) * 1.4142) - var(--strich) / 2) calc(var(--halb) + var(--strich) / 2), 0 calc(var(--halb) + var(--strich) / 2));
          }
          /* The shadow of the boxes (ADR 0074) falls into the gap: the arrow starts behind it. */
          :is(.flow-horizontal, .cycle) > li + li::before { left: calc(-1 * var(--space-gap) - var(--border-width) + var(--abstand) + var(--shadow-offset)); width: calc(var(--space-gap) - 2 * var(--abstand) - var(--shadow-offset)); }
          .flow-vertical { flex-direction: column; align-items: center; }
          .flow-vertical > li { min-width: 50%; }
          .flow-vertical > li + li::before {
            top: calc(-1 * var(--space-gap) - var(--border-width) + var(--abstand) + var(--shadow-offset)); height: calc(var(--space-gap) - 2 * var(--abstand) - var(--shadow-offset));
            left: 50%; width: calc(2 * var(--halb)); margin-left: calc(-1 * var(--halb));
            clip-path: polygon(calc(var(--halb) - var(--strich) / 2) 0, calc(var(--halb) - var(--strich) / 2) calc(100% - calc(var(--strich) * 1.4142) - var(--strich) / 2), 0 calc(100% - calc(var(--strich) * 1.4142) - var(--halb)), 0 calc(100% - var(--halb)), var(--halb) 100%, calc(2 * var(--halb)) calc(100% - var(--halb)), calc(2 * var(--halb)) calc(100% - calc(var(--strich) * 1.4142) - var(--halb)), calc(var(--halb) + var(--strich) / 2) calc(100% - calc(var(--strich) * 1.4142) - var(--strich) / 2), calc(var(--halb) + var(--strich) / 2) 0);
          }
          :is(.group-horizontal, .group-vertical) { display: grid; gap: var(--space-gap); }
          .group-horizontal { grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); }
          .group-vertical { grid-template-columns: 1fr; }
          :is(.group-horizontal, .group-vertical) > li { align-content: center; text-align: center; }
          .box { margin: 0 0 var(--space-block); }
          /* Cycle and pyramid: boxes from an ordered list (ADR 0041). */
          :is(.cycle, .pyramid) { list-style: none; margin: 0 0 var(--space-block); padding: 0; }
          :is(.cycle, .pyramid) > li {
            background: var(--color-surface); color: var(--color-text); border: var(--border-width) solid var(--color-box-border);
            border-radius: var(--radius); padding: var(--space-box-y) var(--space-box-x); align-content: center; text-align: center; box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-box-border);
          }
          :is(.cycle, .pyramid) > li[data-highlight] { background: var(--color-accent); color: var(--color-on-accent); border-color: var(--color-accent); }
          :is(.cycle, .pyramid) > li[data-highlight] mark { background: none; color: inherit; padding: 0; }
          :is(.cycle, .pyramid) > li > :last-child { margin-bottom: 0; }
          /* Cycle: arrows between the boxes, below them a return path from the last to the first. */
          .cycle { --n: 2; --mitte: calc((100% - (var(--n) - 1) * var(--space-gap)) / var(--n) / 2); display: flex; align-items: stretch; gap: var(--space-gap); position: relative; padding-bottom: calc(var(--space-block) * 1.6 + 1em); }
          .cycle:has(> li:nth-child(3)) { --n: 3; }
          .cycle:has(> li:nth-child(4)) { --n: 4; }
          .cycle:has(> li:nth-child(5)) { --n: 5; }
          .cycle:has(> li:nth-child(6)) { --n: 6; }
          .cycle:has(> li:nth-child(7)) { --n: 7; }
          .cycle:has(> li:nth-child(8)) { --n: 8; }
          .cycle > li { flex: 1; min-width: 0; overflow-wrap: anywhere; position: relative; }
          .cycle::after {
            content: ""; position: absolute; left: calc(var(--mitte) - var(--strich) / 2); right: calc(var(--mitte) - var(--strich) / 2); bottom: 0;
            height: calc(var(--space-block) * 1.1 + var(--strich)); border-radius: 0 0 var(--radius) var(--radius);
            box-shadow: inset 0 0 0 var(--strich) var(--color-border); clip-path: inset(var(--strich) 0 0 0);
          }
          /* Return path: line and arrow are drawn to the same measure. The line's center lies under the center of the first and the last
             box (--mitte, from the number of boxes); the arrow sits on its left end, its shaft lies on the line. */
          .cycle::before {
            content: ""; position: absolute; background: var(--color-border);
            left: calc(var(--mitte) - var(--halb)); width: calc(2 * var(--halb));
            bottom: calc(var(--space-block) * 1.1 - 0.1em); height: calc(2 * var(--halb) + 0.4em);
            clip-path: polygon(calc(var(--halb) - var(--strich) / 2) 100%, calc(var(--halb) - var(--strich) / 2) calc(calc(var(--strich) * 1.4142) + var(--strich) / 2), 0 calc(calc(var(--strich) * 1.4142) + var(--halb)), 0 var(--halb), var(--halb) 0, calc(2 * var(--halb)) var(--halb), calc(2 * var(--halb)) calc(calc(var(--strich) * 1.4142) + var(--halb)), calc(var(--halb) + var(--strich) / 2) calc(calc(var(--strich) * 1.4142) + var(--strich) / 2), calc(var(--halb) + var(--strich) / 2) 100%);
          }
          /* Pyramid: the first entry is the top; counted from the bottom each level gets narrower. */
          .pyramid { display: flex; flex-direction: column; align-items: center; gap: calc(var(--space-gap) / 2); }
          .pyramid > li { width: 100%; box-sizing: border-box; }
          .pyramid > li:nth-last-child(2) { width: 84%; }
          .pyramid > li:nth-last-child(3) { width: 68%; }
          .pyramid > li:nth-last-child(4) { width: 52%; }
          .pyramid > li:nth-last-child(5) { width: 36%; }
          .pyramid > li:nth-last-child(n+6) { width: 28%; }
          /* Charts (ADR 0042): the scaffold draws the SVG from the table, which is only visually hidden. The SVG uses the
             pixels of the slide as its measure; text, lines and corners follow the tokens of the Theme. */
          .chart { margin-bottom: var(--space-block); }
          .chart svg { display: block; width: 100%; height: auto; overflow: visible; }
          .chart text { font-family: var(--font-body); font-size: var(--size-sm); font-variant-numeric: tabular-nums; fill: var(--color-text); }
          .chart .titel { font-weight: 700; fill: var(--color-heading); }
          .chart .wert { font-weight: 600; }
          .chart .stark { font-weight: 700; }
          .chart .summe { font-size: calc(var(--size-sm) * 1.7); font-weight: 700; }
          .chart .achse { fill: var(--color-text-muted); font-size: calc(var(--size-sm) * 0.85); }
          .chart .klein { font-size: calc(var(--size-sm) * 0.8); }
          .chart .gitter { stroke: var(--color-chart-grid); stroke-width: min(var(--line-width), 2px); }
          .chart .nulllinie { stroke: var(--color-chart-border); stroke-width: var(--line-width); }
          .chart :is(.bar, .segment, .legende) { stroke: var(--color-chart-border); stroke-width: var(--border-width); stroke-linejoin: round; }
          /* If a table cannot be drawn, it stays visible as an ordinary table. */
          :is(.chart-bar, .chart-bar-horizontal, .chart-bar-stacked, .chart-donut):not(.visually-hidden) { margin: 0 0 var(--space-block); }
          /* Matrix and Vergleich: tables with header cells (ADR 0041). */
          .matrix { border: 0; border-radius: 0; overflow: visible; border-collapse: separate; border-spacing: var(--space-gap) calc(var(--space-gap) / 2); width: calc(100% + 2 * var(--space-gap)); table-layout: fixed; margin: 0 calc(-1 * var(--space-gap)) var(--space-block); }
          /* The spacing between the cells reaches to the table edge: the table sticks out by it so that the cells line up with the content
             of the slide, and the caption is indented by it so that it sits above the first column. */
          .matrix caption { padding-left: var(--space-gap); padding-right: var(--space-gap); }
          .matrix td {
            background: var(--color-surface); color: var(--color-text); border: var(--border-width) solid var(--color-box-border);
            border-radius: var(--radius); padding: var(--space-box-y) var(--space-box-x); text-align: center; box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-box-border);
          }
          .matrix td:empty { background: none; border: 0; box-shadow: none; }
          .matrix th {
            border: var(--border-width) solid var(--color-box-border);
            border-radius: var(--radius); padding: var(--space-box-y) var(--space-box-x); text-align: center; box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-box-border);
          }
          .comparison { table-layout: fixed; }
          .comparison :is(th, td) { text-align: center; }
          .comparison th[scope="row"] { text-align: left; }
          .hierarchy { display: flex; justify-content: center; }
          /* Equal-width columns for siblings: centers lie symmetrically, the parent node's line meets the center. */
          .hierarchy ul, .hierarchy ol { display: grid; grid-auto-flow: column; grid-auto-columns: 1fr; position: relative; padding-top: var(--space-block); margin: 0; }
          .hierarchy li { display: flex; flex-direction: column; align-items: center; position: relative; padding: var(--space-block) 12px 0; }
          .hierarchy > li { padding-top: 0; }
          .hierarchy li::before, .hierarchy li::after {
            content: ""; position: absolute; top: 0; right: 50%; width: 50%; height: var(--space-block);
            border-top: var(--line-width) solid var(--color-border);
          }
          .hierarchy li::after { right: auto; left: 50%; border-left: var(--line-width) solid var(--color-border); }
          .hierarchy li:only-child::before, .hierarchy li:only-child::after { border-top: 0; }
          .hierarchy li:only-child::before { display: none; }
          .hierarchy li:first-child::before, .hierarchy li:last-child::after { border-top: 0; }
          .hierarchy li:last-child::before { border-right: var(--line-width) solid var(--color-border); }
          .hierarchy li:last-child:not(:only-child)::after { border-left: 0; }
          .hierarchy > li::before, .hierarchy > li::after { display: none; }
          .hierarchy ul::before, .hierarchy ol::before {
            content: ""; position: absolute; top: 0; left: 50%; height: var(--space-block); border-left: var(--line-width) solid var(--color-border);
          }
          .hierarchy .node { display: inline-block; text-align: center; }
          .line { display: block; margin: 0 -0.8em; padding: 0 0.8em; min-height: 1.4em; position: relative; }
          .line.highlighted { font-weight: 700; }
          /* The bar of the highlighted row lies in the padding of the block, not at the edge: a thick border does not swallow it that way. Thickness from the line weight, rounding from the Theme's small radius (0 = square). */
          .line.highlighted::before { content: ""; position: absolute; left: 0.2em; top: 0.1em; bottom: 0.1em; width: min(calc(var(--line-width) * 2.5), 0.35em); border-radius: min(var(--radius-small), 0.175em); background: var(--color-accent); }
          /* Consecutive rows share one continuous bar: it runs from row to row and rounds only at the ends. */
          .line.highlighted:has(+ .line.highlighted)::before { bottom: 0; border-bottom-left-radius: 0; border-bottom-right-radius: 0; }
          .line.highlighted + .line.highlighted::before { top: 0; border-top-left-radius: 0; border-top-right-radius: 0; }
          /* File name as a header above the block; line numbers as counters that are neither copied nor read aloud (empty alternative text). */
          pre[data-file]::before { content: attr(data-file); display: block; font-weight: 700; margin: -0.6em -0.8em 0.6em; padding: 0.4em 0.8em; border-bottom: var(--code-border-width) solid var(--color-code-border); }
          code[data-line-numbers] { counter-reset: zeile; }
          code[data-line-numbers] .line { counter-increment: zeile; padding-left: 3em; }
          code[data-line-numbers] .line::after { content: counter(zeile) / ""; position: absolute; left: 0.8em; width: 1.6em; text-align: right; color: var(--color-text-muted); }
          /* Diff: background only supports, „+“ and „-“ appear as characters in the text. */
          .line.diff-added { background: color-mix(in srgb, var(--syntax-string) 18%, transparent); }
          .line.diff-removed { background: color-mix(in srgb, var(--color-error) 18%, transparent); }
          .hljs-keyword, .hljs-built_in, .hljs-meta, .hljs-tag, .hljs-name, .hljs-selector-tag, .hljs-section { color: var(--syntax-keyword); }
          .hljs-string, .hljs-regexp, .hljs-char, .hljs-template-tag, .hljs-template-variable, .hljs-addition { color: var(--syntax-string); }
          .hljs-number, .hljs-literal, .hljs-symbol, .hljs-bullet, .hljs-link { color: var(--syntax-number); }
          .hljs-title, .hljs-type, .hljs-attr, .hljs-attribute, .hljs-property, .hljs-selector-class, .hljs-selector-id, .hljs-selector-attr { color: var(--syntax-function); }
          .hljs-comment, .hljs-quote, .hljs-doctag, .hljs-deletion { color: var(--syntax-comment); font-style: italic; }
          .callout { background: var(--color-accent); color: var(--color-on-accent); padding: var(--space-block); border-radius: var(--radius); }
          .callout a, .callout h3, .callout h4 { color: inherit; }
          .callout > :last-child { margin-bottom: 0; }
          .callout { margin: 0 0 var(--space-block); }
          /* Tinted notices: surface in the variant color, stripe on the left as an inner shadow (follows the corner radius),
             text, links and headings as usual. */
          :is(.callout-info, .callout-success, .callout-warning, .callout-error) { color: var(--color-text); border-radius: var(--radius); padding: var(--space-block); margin: 0 0 var(--space-block); }
          :is(.callout-info, .callout-success, .callout-warning, .callout-error) > :last-child { margin-bottom: 0; }
          @media (forced-colors: active) { :is(.callout-info, .callout-success, .callout-warning, .callout-error) { border: 1px solid CanvasText; border-left-width: 4px; } }
          @media (forced-colors: active) { :is(.callout-info, .callout-success, .callout-warning, .callout-error) > .callout-symbol { forced-color-adjust: none; background: CanvasText; } }
          .callout-info { background: var(--color-info-surface); box-shadow: inset 4px 0 0 var(--color-info); }
          .callout-success { background: var(--color-success-surface); box-shadow: inset 4px 0 0 var(--color-success); }
          .callout-warning { background: var(--color-warning-surface); box-shadow: inset 4px 0 0 var(--color-warning); }
          .callout-error { background: var(--color-error-surface); box-shadow: inset 4px 0 0 var(--color-error); }
          :is(.callout-info, .callout-success, .callout-warning, .callout-error) a { color: var(--color-link); }
          :is(.callout-info, .callout-success, .callout-warning, .callout-error) :is(h3, h4, h5) { color: var(--color-heading); }
          /* Symbol per variant: an element the app puts in front (role="img", aria-label with the label, ADR 0026). */
          :is(.callout-info, .callout-success, .callout-warning, .callout-error) { position: relative; padding-left: calc(var(--space-block) + 4px + 1.6em); }
          :is(.callout-info, .callout-success, .callout-warning, .callout-error) > .callout-symbol { position: absolute; left: calc(var(--space-block) + 4px); top: calc(var(--space-block) + 0.2em); width: 1.1em; height: 1.1em; }
          .callout-info > .callout-symbol { background: var(--color-info); -webkit-mask: url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'%3E%3Ccircle cx='12' cy='12' r='9'/%3E%3Cpath d='M12 11v5M12 7.5h.01'/%3E%3C/svg%3E\") center / contain no-repeat; mask: url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'%3E%3Ccircle cx='12' cy='12' r='9'/%3E%3Cpath d='M12 11v5M12 7.5h.01'/%3E%3C/svg%3E\") center / contain no-repeat; }
          .callout-success > .callout-symbol { background: var(--color-success); -webkit-mask: url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'%3E%3Ccircle cx='12' cy='12' r='9'/%3E%3Cpath d='M8.5 12.5l2.5 2.5l4.5-5'/%3E%3C/svg%3E\") center / contain no-repeat; mask: url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'%3E%3Ccircle cx='12' cy='12' r='9'/%3E%3Cpath d='M8.5 12.5l2.5 2.5l4.5-5'/%3E%3C/svg%3E\") center / contain no-repeat; }
          .callout-warning > .callout-symbol { background: var(--color-warning); -webkit-mask: url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='M12 3.5L21.5 20h-19Z'/%3E%3Cpath d='M12 10v4M12 17h.01'/%3E%3C/svg%3E\") center / contain no-repeat; mask: url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='M12 3.5L21.5 20h-19Z'/%3E%3Cpath d='M12 10v4M12 17h.01'/%3E%3C/svg%3E\") center / contain no-repeat; }
          .callout-error > .callout-symbol { background: var(--color-error); -webkit-mask: url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='M8.1 2.6h7.8l5.5 5.5v7.8l-5.5 5.5H8.1l-5.5-5.5V8.1Z'/%3E%3Cpath d='M12 8v5M12 16.5h.01'/%3E%3C/svg%3E\") center / contain no-repeat; mask: url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='M8.1 2.6h7.8l5.5 5.5v7.8l-5.5 5.5H8.1l-5.5-5.5V8.1Z'/%3E%3Cpath d='M12 8v5M12 16.5h.01'/%3E%3C/svg%3E\") center / contain no-repeat; }
          /* Vorlagen: layouts fill the height below the title; Titelfolie, Statement and Section fill the whole slide. */
          section[aria-roledescription]:has(> .columns, > .columns-2-1, > .columns-1-2, > .title-slide, > .statement, > .section) {
            display: flex; flex-direction: column;
          }
          section[aria-roledescription] > :is(.columns, .columns-2-1, .columns-1-2) { flex: 1; min-height: 0; grid-auto-rows: minmax(0, 1fr); margin: 0; }
          /* Titelfolie, Statement and Section fill the whole slide; colors, alignment and size are set by the Gestaltung. */
          .title-slide, .statement, .section {
            flex: 1; display: flex; flex-direction: column;
            margin: calc(-1 * var(--space-slide)); padding: var(--space-slide);
          }
          .title-slide p { font-size: var(--size-lg); }
          /* Lists: bullets flush with the Folientitel, wrapped lines indented with a hanging indent.
             The scaffold draws the markers itself and hides them from screen readers (the list announces the position). */
          ul:not(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid, .hierarchy, .agenda, .columns, .columns-2-1, .columns-1-2, .hierarchy *), ol:not(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid, .hierarchy, .agenda, .columns, .columns-2-1, .columns-1-2, .hierarchy *) { list-style: none; padding-left: 0; }
          ul:not(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid, .hierarchy, .agenda, .columns, .columns-2-1, .columns-1-2, .hierarchy *) > li, ol:not(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid, .hierarchy, .agenda, .columns, .columns-2-1, .columns-1-2, .hierarchy *) > li { position: relative; padding-left: 1.1em; }
          ol:not(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid, .hierarchy, .agenda, .columns, .columns-2-1, .columns-1-2, .hierarchy *) { counter-reset: liste; }
          ol:not(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid, .hierarchy, .agenda, .columns, .columns-2-1, .columns-1-2, .hierarchy *) > li { counter-increment: liste; padding-left: 1.6em; }
          ul:not(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid, .hierarchy, .agenda, .columns, .columns-2-1, .columns-1-2, .hierarchy *) > li::before { content: "•" / ""; position: absolute; left: 0; }
          li ul:not(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid, .hierarchy, .agenda, .columns, .columns-2-1, .columns-1-2, .hierarchy *) > li::before { content: "◦" / ""; }
          li li ul:not(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid, .hierarchy, .agenda, .columns, .columns-2-1, .columns-1-2, .hierarchy *) > li::before { content: "▪" / ""; }
          ol:not(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical, .cycle, .pyramid, .hierarchy, .agenda, .columns, .columns-2-1, .columns-1-2, .hierarchy *) > li::before { content: counter(liste) "." / ""; position: absolute; left: 0; }
          /* Fitting media: images and videos shrink to the space below title and text, keep their
             aspect ratio (contain) and never grow beyond their natural size; the caption stays visible.
             Only slides and split columns with media become a column for this, all others stay as they are. */
          :is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *):has(> figure, > img:not(.background), > video) { display: flex; flex-direction: column; min-height: 0; }
          :is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *) > figure { flex: 0 1 auto; min-height: 0; display: flex; flex-direction: column; align-items: flex-start; }
          :is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *) > figure > :is(img, video), :is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *) > :is(img:not(.background), video) { flex: 0 1 auto; min-height: 0; max-width: 100%; object-fit: contain; align-self: flex-start; }
          :is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *) > figure > figcaption { flex: none; }
          /* Background image: edge to edge behind the content; box or veil is set by the Gestaltung. */
          section[aria-roledescription]:has(> img.background) { position: relative; }
          section[aria-roledescription] > img.background {
            position: absolute; inset: 0; width: 100%; height: 100%; max-width: none; object-fit: cover; margin: 0; z-index: 0;
          }
          section[aria-roledescription] > img.background.contain { object-fit: contain; }
          /* Title in a box (ADR 0029): the class box on the text of Titelfolie, Section and Statement; surface and colors
             like any box, as wide as the content. */
          :is(.title-slide, .section, .statement) > .box { flex: none; width: fit-content; max-width: 75%; margin: 0; }
          :is(.title-slide, .section, .statement) .box h2 { color: var(--color-heading); }
          :is(.title-slide, .section, .statement) .box > :is(p, h2 ~ p) { color: var(--color-text); }
          /* Full screen (ADR 0027): an image as content across the whole slide; the caption in a box in checked colors. */
          section[aria-roledescription]:has(> figure.fullscreen) { position: relative; }
          section[aria-roledescription] > figure.fullscreen { position: absolute; inset: 0; margin: 0; }
          section[aria-roledescription] > figure.fullscreen > img { width: 100%; height: 100%; max-width: none; object-fit: cover; }
          section[aria-roledescription] > figure.fullscreen > figcaption { position: absolute; left: var(--space-slide); bottom: var(--space-slide); max-width: 60%; background: var(--color-background); color: var(--color-text); padding: calc(var(--space-block) / 2) var(--space-block); border-radius: var(--radius); }
          section[aria-roledescription]:has(> img.background) > :not(img.background) { position: relative; z-index: 1; }
          /* Title with subtitle: <hgroup><h2>…</h2><p>…</p></hgroup> – each paragraph in the group, before or after the title (ADR 0072). */
          hgroup { margin: 0 0 var(--space-block); }
          hgroup > h2 { margin-bottom: 0; }
          hgroup > p { margin: 0; line-height: 1.2; font-size: var(--size-md); }
          .statement h2 { max-width: 85%; }
          .section h2 { margin-bottom: 0; }
          .section p { font-size: var(--size-lg); margin-bottom: calc(var(--space-block) / 2); }
          .title-slide > :last-child, .statement > :last-child { margin-bottom: 0; }
          .agenda { list-style: none; padding-left: 0; counter-reset: agenda; font-size: var(--size-lg); display: flex; flex-direction: column; gap: calc(var(--space-block) / 2); }
          .agenda > li { counter-increment: agenda; display: grid; grid-template-columns: max-content 1fr; column-gap: 0.6em; align-items: baseline; margin: 0; }
          .agenda > li::before { grid-row: 1; min-width: 1.4em; font-weight: 700; }
          .agenda > li > p { grid-column: 2; margin: 0; color: var(--color-text-muted); }
          .agenda > li > p { font-size: var(--size-md); }
          /* Size classes (ADR 0018): explicit choice in the slide, therefore before scaffold and Gestaltung.
             Visual only – a <p class="size-2xl"> remains a paragraph for screen readers. */
        \(Groessenstufe.allCases.map { stufe in
            let zeilenhoehe = [.sm, .md].contains(stufe) ? "text" : "heading"
            return "  .\(stufe.klasse) { font-size: var(\(stufe.token)) !important; line-height: var(--line-height-\(zeilenhoehe)) !important; }"
        }.joined(separator: "\n"))
        """
    }

    static func maskiert(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }
}
