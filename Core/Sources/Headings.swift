import Foundation

/// Slides start at `<h2>`: the `<h1>` belongs to the page that the HTML export wraps around the slides (ADR 0035).
enum Headings {
    /// Raises the headings of an older slide (title as `<h1>`) by one level: `h1` → `h2`, `h2` → `h3` …,
    /// `h6` stays. A slide without `<h1>` is already new and stays, so that opening is repeatable.
    static func adopt(_ html: String) -> String {
        guard html.contains(/<h1[\s>]/.ignoresCase()) else { return html }
        return html.replacing(/<(\/?)h([1-6])(?=[\s>\/])/.ignoresCase()) { hits in
            let layer = Int(hits.2)!
            return "<\(hits.1)h\(min(layer + 1, 6))"
        }
    }
}
