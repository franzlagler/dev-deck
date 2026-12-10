/// A guide on how the agent writes slides correctly. Unlike a check rule it has no number, never triggers
/// a finding and does not appear on the users' rules page (ADR 0033).
public struct AgentWritingGuide: Equatable, Sendable {
    public let title: String
    public let text: String
}

/// Writing aids for the agent only; it reads them with the tool `rules_read`. They are in English like the agent prompt.
public enum AgentWritingAids {
    public static let all: [AgentWritingGuide] = [
        AgentWritingGuide(title: "Code as text",
                          text: "Code is always text in <pre><code class=\"language-swift\">…</code></pre>, never an image. In code, <, > and & are written as &lt;, &gt; and &amp;. Never color it yourself – the app uses the syntax tokens of the theme. For step-by-step highlighting during the talk, set data-steps on the <code>, e.g. data-steps=\"2 | 3-5 | 7, 9\"."),
        AgentWritingGuide(title: "Colors via the theme",
                          text: "Style with classes such as muted, box or callout-info, preferably not with fixed colors (#…, rgb(), color names), transparency or color-mix – not in inline SVG either; they produce a notice, and the user has to check the contrast themselves, so tell them where (there fill=\"var(--color-…)\" or currentColor). Headings, links, code blocks and tables are already styled."),
        AgentWritingGuide(title: "Building blocks instead of images",
                          text: "For flows, groups and structures use <ol class=\"flow-horizontal\">, <ul class=\"group-horizontal\">, <ul class=\"hierarchy\"> with nested lists, <ol class=\"cycle\"> for a cycle, <ol class=\"pyramid\"> for levels that build on each other (the first entry is the top), <table class=\"matrix\"> for a 2×2 matrix or <table class=\"comparison\"> for a comparison (tables with header cells and <caption>) or <div class=\"box\">. Write numbers as a chart as a table with class chart-bar, chart-bar-horizontal, chart-bar-stacked or chart-donut (with <caption> and <th scope>); the app draws the picture. ol when the order matters, otherwise ul. Never write arrows as text – the app draws them."),
        AgentWritingGuide(title: "Spacing, rounding, columns",
                          text: "Spacing via var(--space-block) and var(--space-gap), rounding via var(--radius) for large areas and var(--radius-small) for small elements. For several columns use the classes columns, columns-2-1 and columns-1-2."),
        AgentWritingGuide(title: "Slide properties stay outside the HTML",
                          text: "You set the background with background_set, the slide type with slide_type_set and speaker notes with notes_write. Never write an <img class=\"background\">, a slide-type shell or speaking text into the HTML."),
        AgentWritingGuide(title: "Media and charts",
                          text: "Use only media that media_list names, with src=\"media/<name>\". A chart always has a text alternative."),
        AgentWritingGuide(title: "Working at the same time as the user",
                          text: "Read a slide with slide_read before you change it, and prefer changing with slide_replace. On a write_conflict the user has changed the slide: read it again, keep their change and try again."),
    ]
}
