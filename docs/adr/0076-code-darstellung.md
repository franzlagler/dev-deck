---
status: accepted
---

# File name, line numbers and diff for code blocks

**Decision:** A `Code-Block` (code block) can carry `data-file="Name"` on the `<pre>` (header line from CSS `attr()`) and `data-line-numbers` on the `<code>` (CSS counter with empty alternative text, so that copying and screen readers skip them). `language-diff` splits the code into lines and marks `+`/`-` with `diff-added`/`diff-removed`. The characters stay in the text, and the background color only supports (WCAG 1.4.1).

**Rejected:** Automatic indentation while typing and pasting; marking of individual words (not wanted).

**Consequences:** Everything lives in the scaffold, and the slide file stays free of colors. A switch in the theme for line numbers is not necessary.
