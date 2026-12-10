import Foundation

/// Folien beginnen bei `<h2>`: Die `<h1>` gehört der Seite, die der HTML-Export um die Folien legt (ADR 0035).
enum Ueberschriften {
    /// Hebt die Überschriften einer älteren Folie (Titel als `<h1>`) um eine Ebene: `h1` → `h2`, `h2` → `h3` …,
    /// `h6` bleibt. Eine Folie ohne `<h1>` ist schon neu und bleibt, damit das Öffnen wiederholbar ist.
    static func uebernimm(_ html: String) -> String {
        guard html.contains(/<h1[\s>]/.ignoresCase()) else { return html }
        return html.replacing(/<(\/?)h([1-6])(?=[\s>\/])/.ignoresCase()) { treffer in
            let ebene = Int(treffer.2)!
            return "<\(treffer.1)h\(min(ebene + 1, 6))"
        }
    }
}
