---
status: accepted
---

# Syntaxhervorhebung mit highlight.js über JavaScriptCore im Core

Code-Blöcke und der HTML-Editor werden mit dem gebündelten highlight.js 11.11.1 (BSD-3-Clause, `Core/Sources/Resources/highlightjs/`) eingefärbt, das über JavaScriptCore im Core läuft – ohne WebView, ohne Netz, testbar mit `swift test`. Slides enthalten nur `<pre><code class="language-…">` mit reinem Code; gefärbt wird erst beim Anzeigen, die Farben kommen aus den Syntax-Tokens des Themes. JavaScriptCore ist ein eigenständiges System-Framework und fällt nicht unter das WebKit-Verbot aus ADR 0004; im WebView bleibt JavaScript abgeschaltet.

## Considered Options

- **Splash** (reines Swift): kann nur Swift.
- **tree-sitter**: genau und inkrementell, aber pro Sprache eine C-Grammatik – für Folien überdimensioniert.
- **Shiki oder Prism im WebView**: bräuchte JavaScript in der Vorschau und eine größere Laufzeit.
- **Eingefärbtes HTML in der Slide speichern**: Slides würden unlesbar, schwer diffbar und für den Agent mühsam.

## Consequences

Ein Update von highlight.js heißt: Datei austauschen, Version im Kommentar von `Package.swift` und hier anpassen, Tests laufen lassen. Kommen neue highlight.js-Klassen hinzu, ordnet das Gerüst sie den fünf Syntax-Tokens zu; unbekannte Klassen bleiben in Textfarbe.
