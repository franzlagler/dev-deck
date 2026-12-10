---
status: accepted
---

# Syntax highlighting with highlight.js via JavaScriptCore in the Core

Code blocks and the HTML editor are colored with the bundled highlight.js 11.11.1 (BSD-3-Clause, `Core/Sources/Resources/highlightjs/`), which runs via JavaScriptCore in the Core – without a WebView, without network, testable with `swift test`. Slides contain only `<pre><code class="language-…">` with plain code; coloring happens only on display, and the colors come from the theme's syntax tokens. JavaScriptCore is a standalone system framework and does not fall under the WebKit ban from ADR 0004; in the WebView, JavaScript stays switched off.

## Considered Options

- **Splash** (pure Swift): can only do Swift.
- **tree-sitter**: precise and incremental, but one C grammar per language – oversized for slides.
- **Shiki or Prism in the WebView**: would need JavaScript in the preview and a larger runtime.
- **Store colored HTML in the slide**: slides would become unreadable, hard to diff and tedious for the agent.

## Consequences

Updating highlight.js means: swap the file, adjust the version in the comment of `Package.swift` and here, run the tests. If new highlight.js classes appear, the scaffold maps them to the five syntax tokens; unknown classes stay in text color.
